import os
import librosa
import numpy as np
import pandas as pd
import tensorflow as tf
import matplotlib.pyplot as plt
import seaborn as sns
import json
from sklearn.model_selection import KFold, train_test_split
from sklearn.preprocessing import LabelEncoder
from sklearn.metrics import classification_report, confusion_matrix, f1_score, roc_curve, auc
from sklearn.utils.class_weight import compute_class_weight
from tensorflow.keras.models import Model
from tensorflow.keras.layers import (
    Input, Conv2D, MaxPooling2D, Flatten, Dense, Dropout,
    BatchNormalization
)
from sklearn.metrics import accuracy_score
from tensorflow.keras.utils import to_categorical
from tensorflow.keras.callbacks import EarlyStopping, ReduceLROnPlateau, ModelCheckpoint
import pickle
import random  # Add this import for random augmentation choices

def add_noise(audio_signal, noise_factor=0.005):
    """
    Add controlled Gaussian noise to audio signal
    
    Args:
        audio_signal: The original audio signal
        noise_factor: Controls the amount of noise (0.005-0.05 is a reasonable range)
        
    Returns:
        Noisy audio signal
    """
    noise = np.random.normal(0, audio_signal.std() * noise_factor, audio_signal.shape)
    augmented_signal = audio_signal + noise
    
    # Normalize to prevent clipping
    augmented_signal = librosa.util.normalize(augmented_signal)
    return augmented_signal


def pitch_shift(audio_signal, sr, n_steps=None):
    """
    Apply pitch shifting to audio signal
    
    Args:
        audio_signal: The original audio signal
        sr: Sample rate of the audio
        n_steps: Number of semitones to shift (if None, random shift between -3 and 3)
        
    Returns:
        Pitch-shifted audio signal
    """
    if n_steps is None:
        n_steps = random.uniform(-3, 3)  # Random shift between -3 and 3 semitones
        
    return librosa.effects.pitch_shift(audio_signal, sr=sr, n_steps=n_steps)


def augment_audio(audio_file, augmentation_type=None):
    """
    Apply audio augmentation to a file
    
    Args:
        audio_file: Path to the audio file
        augmentation_type: Type of augmentation ('noise', 'pitch', 'both', None)
                          If None, a random augmentation is selected
        
    Returns:
        Augmented audio signal and sample rate
    """
    # Load audio
    y, sr = librosa.load(audio_file, sr=22050)
    y = librosa.util.normalize(y)
    
    if augmentation_type is None:
        # Randomly select an augmentation
        augmentation_type = random.choice(['noise', 'pitch', 'both', 'none'])
    
    if augmentation_type == 'noise':
        y = add_noise(y, noise_factor=random.uniform(0.002, 0.015))
    elif augmentation_type == 'pitch':
        y = pitch_shift(y, sr)
    elif augmentation_type == 'both':
        # Apply both augmentations
        y = add_noise(y, noise_factor=random.uniform(0.002, 0.015))
        y = pitch_shift(y, sr)
    # 'none' case just returns the original signal
    
    return y, sr
def sanitize_name(name):
    """
    Convert column names to valid TensorFlow scope names.
    Since your CSV already uses underscores, this just handles any other invalid characters.
    """
    # Your column names already have underscores instead of spaces
    # Just handle any other special characters that might cause issues
    return name.replace('-', '_').replace('(', '').replace(')', '')

def simplify_murmur_location(location_str):
    """
    Simplify murmur location combinations into more manageable categories.
    
    Args:
        location_str: String of valve locations (e.g., 'AV+MV+TV')
        
    Returns:
        Simplified category string
    """
    if pd.isna(location_str) or location_str == '' or location_str == 'Unknown':
        return 'Unknown'
        
    locations = set(location_str.split('+'))
    
    # Define simplified categories
    if len(locations) >= 3:
        return 'Multiple_valves'
    elif 'AV' in locations and 'MV' in locations:
        return 'Left_heart'
    elif 'PV' in locations and 'TV' in locations:
        return 'Right_heart'
    elif 'AV' in locations and ('PV' in locations or 'TV' in locations):
        return 'AV_with_right'
    elif 'MV' in locations and ('PV' in locations or 'TV' in locations):
        return 'MV_with_right'
    elif len(locations) == 1:
        return list(locations)[0]  # Keep single valve as is
    else:
        return 'Other_combination'

def extract_audio_features(file_path, sr=22050, max_length=200, apply_augmentation=False, apply_filtering=True):
    """
    Extract audio features with optional noise filtering and augmentation
    
    Args:
        file_path: Path to the audio file
        sr: Sample rate for loading audio
        max_length: Maximum length for feature padding/truncation
        apply_augmentation: Whether to apply data augmentation
        apply_filtering: Whether to apply noise removal filtering
        
    Returns:
        Processed features matrix
    """
    try:
        print(f"Processing file: {file_path}")
        
        # Load original audio
        y, sr = librosa.load(file_path, sr=sr)
        y = librosa.util.normalize(y)
        
        # Apply basic filtering to remove environmental noise if requested
        # This happens BEFORE augmentation to clean the original signal
        if apply_filtering:
            # Bandpass filter (20-400Hz for heart sounds)
            from scipy.signal import butter, filtfilt
            nyquist = 0.5 * sr
            low = 20 / nyquist
            high = 400 / nyquist
            b, a = butter(4, [low, high], btype='band')
            y = filtfilt(b, a, y)
            
            # Remove baseline wander (below 1Hz)
            high_pass = 1 / nyquist
            b_hp, a_hp = butter(2, high_pass, btype='high')
            y = filtfilt(b_hp, a_hp, y)
        
        # Apply augmentation AFTER basic noise filtering if requested
        if apply_augmentation:
            aug_type = random.choice(['noise', 'pitch', 'both', 'none'])
            print(f"  Applying {aug_type} augmentation")
            
            if aug_type == 'noise':
                y = add_noise(y, noise_factor=random.uniform(0.002, 0.015))
            elif aug_type == 'pitch':
                y = pitch_shift(y, sr)
            elif aug_type == 'both':
                y = add_noise(y, noise_factor=random.uniform(0.002, 0.015))
                y = pitch_shift(y, sr)
        
        # Extract standard features
        mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=13)
        spectral_centroid = librosa.feature.spectral_centroid(y=y, sr=sr)
        
        # Use zeros for chroma instead of computing it
        chroma_shape = (12, mfccs.shape[1])
        chroma = np.zeros(chroma_shape)
        
        # Additional features
        zero_crossing_rate = librosa.feature.zero_crossing_rate(y)
        spectral_rolloff = librosa.feature.spectral_rolloff(y=y, sr=sr)
        spectral_bandwidth = librosa.feature.spectral_bandwidth(y=y, sr=sr)
        
        # Stack all features together
        features = np.vstack([
            mfccs, spectral_centroid, chroma,
            zero_crossing_rate, spectral_rolloff, spectral_bandwidth
        ]).T
        
        # Normalize features
        features = (features - np.mean(features, axis=0)) / (np.std(features, axis=0) + 1e-8)
        
        # Pad or trim to ensure consistent length
        if features.shape[0] < max_length:
            pad_width = ((0, max_length - features.shape[0]), (0, 0))
            features = np.pad(features, pad_width, mode='constant')
        else:
            features = features[:max_length, :]
            
        print(f"Feature extraction complete for {file_path}")
        return features
        
    except Exception as e:
        print(f"Error processing {file_path}: {str(e)}")
        import traceback
        traceback.print_exc()
        return np.zeros((max_length, 29))  # Return zeros if error occurs


def process_dataset(audio_folder, csv_file, max_length=200, augment_data=True, augmentation_factor=2):
    """
    Process the murmur dataset with enhanced error handling, logging, data augmentation,
    and simplified murmur location categories.
    
    Args:
        audio_folder: Path to the folder containing patient audio recordings
        csv_file: Path to the CSV file with patient metadata
        max_length: Maximum length for feature padding/truncation
        augment_data: Whether to apply data augmentation
        augmentation_factor: How many augmented copies to create for each sample (1=double the data)
        
    Returns:
        X, encoded_labels, output_dimensions, label_encoders, patient_ids, class_weights
    """
    print(f"Starting dataset processing...")
    print(f"Audio folder: {audio_folder}")
    print(f"CSV file: {csv_file}")
    print(f"Data augmentation: {'Enabled' if augment_data else 'Disabled'}")
    print(f"Using simplified murmur location categories")
    
    if augment_data:
        print(f"Augmentation factor: {augmentation_factor} (will generate {augmentation_factor}x additional samples)")

    # Verify input paths exist
    if not os.path.exists(audio_folder):
        print(f"ERROR: Audio folder '{audio_folder}' does not exist!")
        return None, None, None, None, None, None

    if not os.path.exists(csv_file):
        print(f"ERROR: CSV file '{csv_file}' does not exist!")
        return None, None, None, None, None, None

    # Load CSV data
    try:
        df = pd.read_csv(csv_file)
        print(f"Successfully loaded CSV with {len(df)} total entries")
    except Exception as e:
        print(f"ERROR loading CSV file: {str(e)}")
        return None, None, None, None, None, None

    # Filter only patients with "Present" murmur
    df = df[df['Murmur'] == 'Present'].reset_index(drop=True)
    print(f"Number of patients with present murmur: {len(df)}")

    if len(df) == 0:
        print("ERROR: No patients with 'Present' murmur found in the CSV!")
        return None, None, None, None, None, None

    X = []
    patient_ids = []

    # Define the specific labels we want to use
    label_columns = [
        'Murmur_locations', 
        'Systolic_murmur_timing', 
        'Systolic_murmur_shape', 
        'Systolic_murmur_grading',
        'Systolic_murmur_pitch', 
        'Systolic_murmur_quality'
    ]

    # Check if these columns exist
    missing_columns = [col for col in label_columns if col not in df.columns]
    if missing_columns:
        print(f"ERROR: Missing columns in CSV: {missing_columns}")
        print(f"Available columns: {df.columns.tolist()}")
        return None, None, None, None, None, None

    labels = {col: [] for col in label_columns}
    processed_patients = set()

    # Track original vs. simplified location mappings for reporting
    location_mapping = {}

    # Check directory structure for first patient
    if len(df) > 0:
        first_patient = str(df.iloc[0]['Patient ID'])
        patient_path = os.path.join(audio_folder, first_patient)
        print(f"Looking for first patient folder at: {patient_path}")
        if os.path.exists(patient_path):
            print(f"First patient directory exists.")
            contents = os.listdir(patient_path)
            print(f"Contents ({len(contents)} files): {contents[:5]}{'...' if len(contents) > 5 else ''}")
            
            # Check for audio files
            audio_files = [f for f in contents if f.endswith(('.wav', '.mp3'))]
            print(f"Found {len(audio_files)} audio files for first patient")
            if not audio_files:
                print("WARNING: No .wav or .mp3 files found. Check file extensions.")
                print(f"File examples: {contents[:3]}")
        else:
            print(f"WARNING: First patient directory doesn't exist! Check your path structure.")

    # Process each patient
    success_count = 0
    for i, (_, row) in enumerate(df.iterrows()):
        print(f"\nProcessing patient {i+1}/{len(df)} (ID: {row['Patient ID']})")
        
        patient_id = str(row['Patient ID'])
        
        # Skip if we've already processed this patient
        if patient_id in processed_patients:
            print(f"  Skipping already processed patient {patient_id}")
            continue
            
        processed_patients.add(patient_id)
        
        patient_folder = os.path.join(audio_folder, patient_id)
        if not os.path.exists(patient_folder):
            print(f"  WARNING: Folder not found for patient {patient_id}")
            print(f"  Expected path: {patient_folder}")
            continue
        
        # Get all audio files for this patient
        try:
            all_files = os.listdir(patient_folder)
            print(f"  Found {len(all_files)} files in patient folder")
            audio_files = [f for f in all_files if f.endswith(('.wav', '.mp3'))]
            
            if not audio_files:
                print(f"  WARNING: No audio files (.wav, .mp3) found for patient {patient_id}")
                print(f"  Files in directory: {all_files[:5]}{'...' if len(all_files) > 5 else ''}")
                continue
                
            print(f"  Found {len(audio_files)} audio files: {audio_files[:5]}{'...' if len(audio_files) > 5 else ''}")
        except Exception as e:
            print(f"  ERROR listing directory for patient {patient_id}: {str(e)}")
            continue
        
        # Extract locations from the 'Locations' column for logging/information
        try:
            locations = str(row.get('Locations', '')).split('+')
            print(f"  Locations from CSV: {locations}")
            
            if not locations or locations == ['']:
                print(f"  WARNING: No locations specified for patient {patient_id}")
                # We'll still try to process based on filenames
                
        except Exception as e:
            print(f"  ERROR processing locations for patient {patient_id}: {str(e)}")
            continue
        
        # Map audio files to their recording locations based on filename
        location_files = {}
        for loc in ['AV', 'PV', 'TV', 'MV']:
            # Look for files that contain the location code in their name
            matching_files = [f for f in audio_files if f'_{loc}.' in f]
            if matching_files:
                location_files[loc] = os.path.join(patient_folder, matching_files[0])
                print(f"  Mapped {loc} to file: {matching_files[0]}")
            else:
                print(f"  No file found for {loc} location")
        
        print(f"  Mapped locations to files: {location_files}")
        
        # Get features for each standard recording location
        patient_features = []
        try:
            for loc in ['AV', 'PV', 'TV', 'MV']:
                if loc in location_files:
                    print(f"  Extracting features for {loc} location")
                    features = extract_audio_features(location_files[loc], max_length=max_length, apply_augmentation=False)
                    patient_features.append(features)
                else:
                    print(f"  No recording for {loc} location, using zeros")
                    patient_features.append(np.zeros((max_length, 29)))
            
            # Stack features for all locations
            combined_features = np.concatenate(patient_features, axis=1)
            X.append(combined_features)
            patient_ids.append(patient_id)
            
            # Add labels for this patient with simplified murmur locations
            for col in label_columns:
                value = row.get(col, 'Unknown')
                if pd.isna(value) or value == '':
                    value = 'Unknown'
                
                # Apply simplification to Murmur_locations
                if col == 'Murmur_locations':
                    original_location = value
                    simplified_location = simplify_murmur_location(value)
                    
                    # Store mapping for later reporting
                    if original_location not in location_mapping:
                        location_mapping[original_location] = simplified_location
                    
                    print(f"  Simplified location: {original_location} → {simplified_location}")
                    value = simplified_location
                
                labels[col].append(value)
            
            # Apply data augmentation if enabled
            if augment_data:
                for aug_idx in range(augmentation_factor):
                    aug_patient_features = []
                    print(f"  Creating augmented sample #{aug_idx+1} for patient {patient_id}")
                    
                    for loc in ['AV', 'PV', 'TV', 'MV']:
                        if loc in location_files:
                            # Choose random augmentation for each location
                            aug_type = random.choice(['noise', 'pitch', 'both'])
                            print(f"    Applying {aug_type} augmentation to {loc} location")
                            features = extract_audio_features(location_files[loc], max_length=max_length, apply_augmentation=True)
                            aug_patient_features.append(features)
                        else:
                            aug_patient_features.append(np.zeros((max_length, 29)))
                    
                    combined_aug_features = np.concatenate(aug_patient_features, axis=1)
                    X.append(combined_aug_features)
                    patient_ids.append(f"{patient_id}_aug{aug_idx+1}")  # Mark as augmented
                    
                    # Add same labels for augmented data
                    for col in label_columns:
                        labels[col].append(labels[col][-1])  # Use same label as original
                
            success_count += 1
            print(f"  ✓ Successfully processed patient {patient_id}")
            
        except Exception as e:
            print(f"  ERROR processing features for patient {patient_id}: {str(e)}")
            import traceback
            traceback.print_exc()
            continue

    print(f"\nSuccessfully processed {success_count} out of {len(df)} patients with present murmur")
    if augment_data:
        print(f"Generated {len(X) - success_count} augmented samples")
        print(f"Total samples after augmentation: {len(X)}")

    # Print location mapping table
    print("\nOriginal to Simplified Murmur Location Mapping:")
    for original, simplified in location_mapping.items():
        print(f"  {original} → {simplified}")

    if success_count == 0:
        print("ERROR: No patients were successfully processed!")
        return None, None, None, None, None, None

    # Convert to numpy array
    X = np.array(X)
    print(f"Feature array shape: {X.shape}")

    # Print murmur location category distribution
    if 'Murmur_locations' in labels:
        print("\nSimplified Murmur Location Categories:")
        simplified_counts = {}
        for loc in labels['Murmur_locations']:
            simplified_counts[loc] = simplified_counts.get(loc, 0) + 1
        
        for category, count in sorted(simplified_counts.items(), key=lambda x: x[1], reverse=True):
            print(f"  {category}: {count} samples")

    # Handle label encoding and compute class weights for imbalanced classes
    label_encoders, encoded_labels, output_dimensions, class_weights = {}, {}, {}, {}

    for label_name, label_list in labels.items():
        print(f"\nProcessing label: {label_name}")
        print(f"Unique values: {set(label_list)}")
        
        le = LabelEncoder()
        encoded = le.fit_transform(label_list)
        encoded_categorical = to_categorical(encoded)
        
        # Compute class weights for imbalanced classes
        weights = compute_class_weight(
            class_weight='balanced',
            classes=np.unique(encoded),
            y=encoded
        )
        class_weights[label_name] = {i: w for i, w in enumerate(weights)}
        
        label_encoders[label_name] = le
        encoded_labels[label_name] = encoded_categorical
        output_dimensions[label_name] = len(le.classes_)
        
        # Print class distribution
        print(f"{label_name} classes:")
        for i, cls in enumerate(le.classes_):
            count = np.sum(encoded == i)
            print(f"  {cls}: {count} samples (weight: {weights[i]:.2f})")

    print("\nDataset processing complete!")
    return X, encoded_labels, output_dimensions, label_encoders, patient_ids, class_weights

def build_model(input_shape, output_dimensions):
    inputs = Input(shape=input_shape)
    
    # Add channel dimension for Conv2D
    x = tf.keras.layers.Reshape((*input_shape, 1))(inputs)

    # CNN layers
    x = Conv2D(32, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)

    x = Conv2D(64, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)

    x = Conv2D(128, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)

    x = Conv2D(256, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)

    x = Flatten()(x)

    # Shared features layer
    shared_features = Dense(512, activation='relu')(x)
    shared_features = BatchNormalization()(shared_features)
    shared_features = Dropout(0.5)(shared_features)

    # Separate branch for each output label using sanitized names
    outputs = {}
    name_mapping = {}  # Store mapping between original and sanitized names

    for name, dim in output_dimensions.items():
        # Sanitize name for layer
        sanitized_name = sanitize_name(name)
        name_mapping[name] = sanitized_name
        
        # Create branch
        branch = Dense(256, activation='relu')(shared_features)
        branch = BatchNormalization()(branch)
        branch = Dropout(0.4)(branch)
        branch = Dense(128, activation='relu')(branch)
        branch = Dropout(0.3)(branch)
        outputs[name] = Dense(dim, activation='softmax', name=sanitized_name)(branch)

    model = Model(inputs=inputs, outputs=list(outputs.values()))

    # Build loss and metrics dictionaries using sanitized names
    loss_dict = {}
    metrics_dict = {}

    for original_name, sanitized_name in name_mapping.items():
        loss_dict[sanitized_name] = 'categorical_crossentropy'
        metrics_dict[sanitized_name] = [
            'accuracy',
            tf.keras.metrics.AUC(name=f'{sanitized_name}_auc'),
            tf.keras.metrics.Precision(name=f'{sanitized_name}_precision'),
            tf.keras.metrics.Recall(name=f'{sanitized_name}_recall')
        ]

    # Compile model
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=0.0005),
        loss=loss_dict,
        metrics=metrics_dict
    )

    return model, name_mapping

def calculate_metrics(y_true, y_pred, label_encoder):
    y_true_class = np.argmax(y_true, axis=1)
    y_pred_class = np.argmax(y_pred, axis=1)

    # Find the unique classes actually present in this data
    unique_classes = np.unique(np.concatenate((y_true_class, y_pred_class)))
    present_class_names = [label_encoder.classes_[i] for i in unique_classes]

    # Calculate various metrics
    try:
        # Create report with only the classes present in the data
        report = classification_report(
            y_true_class, 
            y_pred_class, 
            labels=unique_classes,  # Use only the class indices that are present
            target_names=present_class_names,  # Use only the class names that are present
            output_dict=True
        )
    except Exception as e:
        print(f"Error generating classification report: {e}")
        # Create a minimal report when there's an error
        report = {
            'accuracy': accuracy_score(y_true_class, y_pred_class),
            'weighted avg': {
                'precision': 0,
                'recall': 0,
                'f1-score': 0,
                'support': len(y_true_class)
            }
        }
        for cls_idx in unique_classes:
            cls_name = label_encoder.classes_[cls_idx]
            report[cls_name] = {
                'precision': 0,
                'recall': 0,
                'f1-score': 0,
                'support': np.sum(y_true_class == cls_idx)
            }

    # Calculate F1 score (weighted)
    f1 = f1_score(y_true_class, y_pred_class, average='weighted')

    # Calculate AUC for each class (one-vs-rest)
    auc_scores = []
    for i in range(len(label_encoder.classes_)):
        # Check if this class is present in the data
        if i in unique_classes:
            y_true_binary = (y_true_class == i).astype(int)
            y_pred_prob = y_pred[:, i]
            try:
                fpr, tpr, _ = roc_curve(y_true_binary, y_pred_prob)
                auc_val = auc(fpr, tpr)
                auc_scores.append(auc_val)
            except Exception:
                auc_scores.append(float('nan'))
        else:
            # Class not present, can't calculate AUC
            auc_scores.append(float('nan'))

    # Confusion matrix
    cm = confusion_matrix(y_true_class, y_pred_class, labels=unique_classes)

    return {
        'report': report,
        'f1_weighted': f1,
        'auc_scores': auc_scores,
        'confusion_matrix': cm,
        'unique_classes': unique_classes,
        'present_class_names': present_class_names
    }

def plot_metrics(metrics, label_name, label_encoder, output_dir=None):
    # Plot confusion matrix
    plt.figure(figsize=(10, 8))
    
    # Get the present class names from metrics
    if 'present_class_names' in metrics:
        present_classes = metrics['present_class_names']
    else:
        # Fallback to all classes if not provided
        present_classes = label_encoder.classes_

    sns.heatmap(
        metrics['confusion_matrix'], 
        annot=True, 
        fmt='d', 
        cmap='Blues',
        xticklabels=present_classes,
        yticklabels=present_classes
    )
    plt.title(f'Confusion Matrix for {label_name}')
    plt.ylabel('True Label')
    plt.xlabel('Predicted Label')
    if output_dir:
        plt.savefig(os.path.join(output_dir, f'{label_name}_confusion_matrix.png'))
    plt.close()

    # Print classification report
    print(f"\n--- {label_name} Classification Metrics ---")
    print(f"Weighted F1-Score: {metrics['f1_weighted']:.4f}")

    # Print AUC scores for each class
    print("AUC Scores (One-vs-Rest):")
    for i, (cls, auc_val) in enumerate(zip(label_encoder.classes_, metrics['auc_scores'])):
        print(f"  {cls}: {auc_val:.4f}")

    # Print detailed report only for classes present in the report
    report = metrics['report']
    print("\nClassification Report:")
    for cls_name, stats in report.items():
        # Skip summary metrics
        if cls_name in ['accuracy', 'macro avg', 'weighted avg', 'samples avg']:
            continue
            
        # Make sure stats is a dictionary
        if isinstance(stats, dict):
            precision = stats.get('precision', float('nan'))
            recall = stats.get('recall', float('nan'))
            f1 = stats.get('f1-score', float('nan'))
            support = stats.get('support', 0)
            print(f"  {cls_name}: Precision={precision:.4f}, Recall={recall:.4f}, F1={f1:.4f}, Support={support}")


def run_cross_validation(X, encoded_labels, output_dimensions, label_encoders, class_weights, patient_ids, n_folds=5, output_dir=None):
    """
    Run k-fold cross-validation on the model.
    
    Args:
        X: Feature matrix
        encoded_labels: Dictionary of one-hot encoded labels
        output_dimensions: Dictionary of output dimensions for each label
        label_encoders: Dictionary of label encoders
        class_weights: Class weights for handling imbalance (not used for multi-output)
        patient_ids: List of patient IDs
        n_folds: Number of folds for cross-validation
        output_dir: Directory to save results
        
    Returns:
        Dictionary of metrics for each label across folds
    """
    kf = KFold(n_splits=n_folds, shuffle=True, random_state=42)

    # Dictionary to store metrics for each fold and each label
    cv_metrics = {label: [] for label in encoded_labels.keys()}

    # Array of unique patient IDs for fold splitting
    unique_patient_ids = np.array(list(set(patient_ids)))
    unique_indices = np.arange(len(unique_patient_ids))

    fold = 1
    for train_idx, test_idx in kf.split(unique_indices):
        print(f"\n===== Fold {fold}/{n_folds} =====")
        
        # Get patient IDs for this fold
        train_patients = unique_patient_ids[train_idx]
        test_patients = unique_patient_ids[test_idx]
        
        # Create masks for selecting data
        train_mask = np.array([pid in train_patients for pid in patient_ids])
        test_mask = np.array([pid in test_patients for pid in patient_ids])
        
        # Split data by patient
        X_train, X_test = X[train_mask], X[test_mask]
        y_train = {label: data[train_mask] for label, data in encoded_labels.items()}
        y_test = {label: data[test_mask] for label, data in encoded_labels.items()}
        
        print(f"Train set: {len(X_train)} patients, Test set: {len(X_test)} patients")
        
        # Build and train model - now returns name mapping too
        model, name_mapping = build_model(input_shape=X_train.shape[1:], output_dimensions=output_dimensions)
        
        # Store the mapping of original to sanitized names for this fold
        if output_dir:
            fold_dir = os.path.join(output_dir, f'fold_{fold}')
            os.makedirs(fold_dir, exist_ok=True)
            with open(os.path.join(fold_dir, 'name_mapping.txt'), 'w') as f:
                for orig, sanitized in name_mapping.items():
                    f.write(f"{orig} -> {sanitized}\n")
        
        # Callbacks
        early_stop = EarlyStopping(monitor='val_loss', patience=90, restore_best_weights=True)
        reduce_lr = ReduceLROnPlateau(monitor='val_loss', factor=0.5, patience=5, min_lr=1e-6)
        
        if output_dir:
            checkpoint_path = os.path.join(fold_dir, 'best_model.h5')
            model_checkpoint = ModelCheckpoint(checkpoint_path, monitor='val_loss', save_best_only=True)
            callbacks = [early_stop, reduce_lr, model_checkpoint]
        else:
            callbacks = [early_stop, reduce_lr]
        
        # Train model without class weights (not supported for multi-output models)
        print("Training model without class weights (not supported for multi-output models)")
        history = model.fit(
            X_train, 
            y_train,
            validation_split=0.2,
            epochs=20,
            batch_size=16,
            callbacks=callbacks,
            verbose=1
        )
        
        # Save training history plot
        if output_dir:
            plt.figure(figsize=(15, 10))
            plot_idx = 1
            for label_name, sanitized_name in name_mapping.items():
                plt.subplot(3, 3, plot_idx)
                if f'{sanitized_name}_accuracy' in history.history:
                    plt.plot(history.history[f'{sanitized_name}_accuracy'])
                    plt.plot(history.history[f'val_{sanitized_name}_accuracy'])
                    plt.title(f'{label_name} (Fold {fold})')
                    plt.ylabel('Accuracy')
                    plt.xlabel('Epoch')
                    plt.legend(['Train', 'Validation'], loc='lower right')
                plot_idx += 1
                if plot_idx > 9:  # Limit to 9 subplots
                    break
            plt.tight_layout()
            plt.savefig(os.path.join(fold_dir, 'training_history.png'))
            plt.close()
        
        # Evaluate model
        print(f"Evaluating fold {fold} model...")
        predictions = model.predict(X_test)
        
        # Process metrics for each label
        for i, (label_name, y_true) in enumerate(y_test.items()):
            # Get prediction by index (order is preserved from outputs list)
            y_pred = predictions[i]
            metrics = calculate_metrics(y_true, y_pred, label_encoders[label_name])
            cv_metrics[label_name].append(metrics)
            
            # Plot metrics for this fold
            if output_dir:
                fold_label_dir = os.path.join(fold_dir, sanitize_name(label_name))
                os.makedirs(fold_label_dir, exist_ok=True)
                plot_metrics(metrics, f"{label_name} (Fold {fold})", label_encoders[label_name], fold_label_dir)
        
        # Clear backend session to free memory
        tf.keras.backend.clear_session()
        
        fold += 1

    # Calculate and display average metrics across folds
    print("\n===== Cross-Validation Results =====")

    # Create summary file
    if output_dir:
        summary_file = os.path.join(output_dir, 'cross_validation_summary.txt')
        with open(summary_file, 'w') as f:
            f.write("===== Cross-Validation Results =====\n\n")

    for label_name, metrics_list in cv_metrics.items():
        print(f"\n--- {label_name} ---")
        
        # Average F1 score
        avg_f1 = np.mean([m['f1_weighted'] for m in metrics_list])
        f1_std = np.std([m['f1_weighted'] for m in metrics_list])
        print(f"Average Weighted F1-Score: {avg_f1:.4f} ± {f1_std:.4f}")
        
        # Average AUC for each class
        avg_auc = np.nanmean([m['auc_scores'] for m in metrics_list], axis=0)
        auc_std = np.nanstd([m['auc_scores'] for m in metrics_list], axis=0)
        
        print("Average AUC Scores (One-vs-Rest):")
        for i, (cls, auc_val, std_val) in enumerate(zip(label_encoders[label_name].classes_, avg_auc, auc_std)):
            print(f"  {cls}: {auc_val:.4f} ± {std_val:.4f}")
        
        # Write to summary file
        if output_dir:
            with open(summary_file, 'a') as f:
                f.write(f"\n--- {label_name} ---\n")
                f.write(f"Average Weighted F1-Score: {avg_f1:.4f} ± {f1_std:.4f}\n")
                f.write("Average AUC Scores (One-vs-Rest):\n")
                for i, (cls, auc_val, std_val) in enumerate(zip(label_encoders[label_name].classes_, avg_auc, auc_std)):
                    f.write(f"  {cls}: {auc_val:.4f} ± {std_val:.4f}\n")

    if output_dir:
        print(f"\nCross-validation summary saved to {summary_file}")

    return cv_metrics

def train_final_model(X, encoded_labels, output_dimensions, label_encoders, class_weights, patient_ids, output_dir):
    """
    Train the final model on the entire dataset after cross-validation.
    
    Args:
        X: Feature matrix of shape (n_samples, time_steps, features)
        encoded_labels: Dictionary mapping label names to one-hot encoded labels
        output_dimensions: Dictionary mapping label names to number of classes
        label_encoders: Dictionary of LabelEncoder objects for each label
        class_weights: Dictionary of class weights (not used due to multi-output model)
        patient_ids: List of patient IDs corresponding to samples
        output_dir: Directory to save model and results
        
    Returns:
        model: Trained final model
        all_metrics: Dictionary of evaluation metrics
    """
    # Create final model directory
    final_model_dir = os.path.join(output_dir, 'final_model')
    os.makedirs(final_model_dir, exist_ok=True)

    # Reserve 20% for final testing, stratified by patient
    unique_patient_ids = list(set(patient_ids))
    train_patient_ids, test_patient_ids = train_test_split(
        unique_patient_ids, test_size=0.2, random_state=42
    )

    # Create masks for patient-based splitting
    train_mask = np.array([pid in train_patient_ids for pid in patient_ids])
    test_mask = np.array([pid in test_patient_ids for pid in patient_ids])

    X_train, X_test = X[train_mask], X[test_mask]
    y_train = {label: data[train_mask] for label, data in encoded_labels.items()}
    y_test = {label: data[test_mask] for label, data in encoded_labels.items()}

    print(f"Final model - Train set: {len(X_train)} patients, Test set: {len(X_test)} patients")

    # Build model - get both model and name mapping
    model, name_mapping = build_model(input_shape=X.shape[1:], output_dimensions=output_dimensions)

    # Save the name mapping
    with open(os.path.join(final_model_dir, 'name_mapping.json'), 'w') as f:
        json.dump({k: v for k, v in name_mapping.items()}, f, indent=4)

    # Callbacks
    early_stop = EarlyStopping(monitor='val_loss', patience=90, restore_best_weights=True)
    reduce_lr = ReduceLROnPlateau(monitor='val_loss', factor=0.5, patience=5, min_lr=1e-6)
    checkpoint_path = os.path.join(final_model_dir, 'best_model.h5')
    model_checkpoint = ModelCheckpoint(checkpoint_path, monitor='val_loss', save_best_only=True)

    # Train model - without class_weights (not supported for multi-output models)
    print("\nTraining final model on all training data...")
    history = model.fit(
        X_train, 
        y_train,
        validation_split=0.15,
        epochs=30,
        batch_size=16,
        callbacks=[early_stop, reduce_lr, model_checkpoint],
        verbose=1
    )

    # Save training history
    with open(os.path.join(final_model_dir, 'training_history.pkl'), 'wb') as f:
        pickle.dump(history.history, f)

    # Plot training history
    plt.figure(figsize=(15, 12))
    plot_idx = 1
    for label_name, sanitized_name in name_mapping.items():
        plt.subplot(3, 3, plot_idx)
        if f'{sanitized_name}_accuracy' in history.history:
            plt.plot(history.history[f'{sanitized_name}_accuracy'])
            plt.plot(history.history[f'val_{sanitized_name}_accuracy'])
            plt.title(f'{label_name}')
            plt.ylabel('Accuracy')
            plt.xlabel('Epoch')
            plt.legend(['Train', 'Validation'], loc='lower right')
        plot_idx += 1
        if plot_idx > 9:  # Limit to 9 subplots
            break

    plt.tight_layout()
    plt.savefig(os.path.join(final_model_dir, 'training_history.png'))
    plt.close()

    # Save the model
    model.save(os.path.join(final_model_dir, 'model.h5'))

    # Save label encoders
    with open(os.path.join(final_model_dir, 'label_encoders.pkl'), 'wb') as f:
        pickle.dump(label_encoders, f)

    # Save output dimensions
    with open(os.path.join(final_model_dir, 'output_dimensions.json'), 'w') as f:
        json.dump({k: int(v) for k, v in output_dimensions.items()}, f, indent=4)

    # Evaluate on test set
    print("\nEvaluating final model on test set...")
    predictions = model.predict(X_test)

    # Generate comprehensive evaluation report
    all_metrics = {}

    # Create a summary file
    summary_file = os.path.join(final_model_dir, 'evaluation_summary.txt')
    with open(summary_file, 'w') as f:
        f.write("FINAL MODEL EVALUATION SUMMARY\n")
        f.write("=============================\n\n")

    for i, (label_name, y_true) in enumerate(y_test.items()):
        y_pred = predictions[i]
        metrics = calculate_metrics(y_true, y_pred, label_encoders[label_name])
        all_metrics[label_name] = metrics
        
        # Create directory for this label's results
        label_dir = os.path.join(final_model_dir, sanitize_name(label_name))
        os.makedirs(label_dir, exist_ok=True)
        
        # Plot metrics
        plot_metrics(metrics, label_name, label_encoders[label_name], label_dir)
        
        # Save confusion matrix as CSV
        cm_df = pd.DataFrame(
            metrics['confusion_matrix'],
            index=metrics['present_class_names'],  # Use present classes instead of all classes
            columns=metrics['present_class_names']  # Use present classes instead of all classes
        )
        cm_df.to_csv(os.path.join(label_dir, 'confusion_matrix.csv'))
        
        # Save detailed metrics
        with open(os.path.join(label_dir, 'metrics.json'), 'w') as f:
            # Convert numpy values to Python types for JSON serialization
            report_dict = {}
            for key, value in metrics['report'].items():
                if isinstance(value, dict):
                    report_dict[key] = {k: float(v) if isinstance(v, (np.float32, np.float64)) else v 
                                    for k, v in value.items()}
                else:
                    report_dict[key] = float(value) if isinstance(value, (np.float32, np.float64)) else value
            
            json.dump({
                'f1_weighted': float(metrics['f1_weighted']),
                'auc_scores': [float(x) for x in metrics['auc_scores']],
                'report': report_dict
            }, f, indent=4)
        
        # Add to summary file
        with open(summary_file, 'a') as f:
            f.write(f"\n--- {label_name} ---\n")
            f.write(f"Weighted F1-Score: {metrics['f1_weighted']:.4f}\n")
            
            f.write("AUC Scores (One-vs-Rest):\n")
            for j, (cls, auc_val) in enumerate(zip(label_encoders[label_name].classes_, metrics['auc_scores'])):
                f.write(f"  {cls}: {auc_val:.4f}\n")
                
            f.write("\nDetailed Classification Report:\n")
            for cls, stats in metrics['report'].items():
                if cls not in ['accuracy', 'macro avg', 'weighted avg']:
                    f.write(f"  {cls}: Precision={stats['precision']:.4f}, ")
                    f.write(f"Recall={stats['recall']:.4f}, F1={stats['f1-score']:.4f}, ")
                    f.write(f"Support={stats['support']}\n")
                    
            f.write("\n" + "-"*50 + "\n")

    print(f"Evaluation results saved to {final_model_dir}")

 
    return model, all_metrics

def main():
    """
    Main function to train and evaluate heart murmur characteristics classification model
    with simplified murmur location categories to reduce overfitting.
    """
    # Define paths
    audio_folder = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\Severity Model\new_balance_data"
    csv_file = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\Severity Model\new_balance_data.csv"
    output_dir = 'murmur_severity_model_output'
    os.makedirs(output_dir, exist_ok=True)

    print("Processing dataset with simplified murmur location categories...")
    X, encoded_labels, output_dimensions, label_encoders, patient_ids, class_weights = process_dataset(
        audio_folder, csv_file, max_length=200, augment_data=True, augmentation_factor=2
    )
    
    if X is None:
        print("ERROR: Dataset processing failed. Exiting.")
        return

    # Save data information with location simplification documentation
    with open(os.path.join(output_dir, 'dataset_info.txt'), 'w') as f:
        f.write(f"Total patients: {len(patient_ids)}\n")
        f.write(f"Total samples (including augmentation): {len(X)}\n")
        f.write(f"Feature shape: {X.shape}\n\n")
        
        # Document murmur location simplification schema
        f.write("SIMPLIFIED MURMUR LOCATION CATEGORIES\n")
        f.write("====================================\n")
        f.write("To reduce overfitting and improve generalization, murmur locations have been simplified:\n")
        f.write("  - 'Multiple_valves': 3 or more valves involved\n")
        f.write("  - 'Left_heart': AV+MV combinations\n")
        f.write("  - 'Right_heart': PV+TV combinations\n")
        f.write("  - 'AV_with_right': AV with either PV or TV\n")
        f.write("  - 'MV_with_right': MV with either PV or TV\n")
        f.write("  - Single valves remain unchanged (AV, MV, PV, TV)\n")
        f.write("  - 'Other_combination': Any other combination not covered above\n\n")
        
        # Class distributions
        for label_name, encoded_label in encoded_labels.items():
            f.write(f"{label_name} classes:\n")
            classes = label_encoders[label_name].classes_
            
            # Count instances of each class
            class_counts = {}
            for i, cls in enumerate(classes):
                count = np.sum(np.argmax(encoded_label, axis=1) == i)
                class_counts[cls] = count
            
            # Write sorted by count
            for cls, count in sorted(class_counts.items(), key=lambda x: x[1], reverse=True):
                f.write(f"  {cls}: {count} samples\n")
            
            f.write(f"Total classes: {len(classes)}\n\n")

    # Run cross-validation
    print("\nRunning 5-fold cross-validation with simplified murmur locations...")
    cv_metrics = run_cross_validation(
        X, encoded_labels, output_dimensions, label_encoders, 
        class_weights, patient_ids, n_folds=5, output_dir=output_dir
    )

    # Save cross-validation results
    with open(os.path.join(output_dir, 'cv_metrics.pkl'), 'wb') as f:
        pickle.dump(cv_metrics, f)

    # Train final model
    print("\nTraining final model with simplified murmur locations...")
    final_model, test_metrics = train_final_model(
        X, encoded_labels, output_dimensions, label_encoders, 
        class_weights, patient_ids, output_dir
    )

    # Generate a prediction function to use in production
    prediction_script = """
import os
import numpy as np
import librosa
import pickle
import tensorflow as tf
from tensorflow.keras.models import load_model

def simplify_murmur_location(location_str):
    \"\"\"
    Simplify murmur location combinations into more manageable categories.
    
    Args:
        location_str: String of valve locations (e.g., 'AV+MV+TV')
        
    Returns:
        Simplified category string
    \"\"\"
    if location_str is None or location_str == '' or location_str == 'Unknown':
        return 'Unknown'
        
    locations = set(location_str.split('+'))
    
    # Define simplified categories
    if len(locations) >= 3:
        return 'Multiple_valves'
    elif 'AV' in locations and 'MV' in locations:
        return 'Left_heart'
    elif 'PV' in locations and 'TV' in locations:
        return 'Right_heart'
    elif 'AV' in locations and ('PV' in locations or 'TV' in locations):
        return 'AV_with_right'
    elif 'MV' in locations and ('PV' in locations or 'TV' in locations):
        return 'MV_with_right'
    elif len(locations) == 1:
        return list(locations)[0]  # Keep single valve as is
    else:
        return 'Other_combination'

def extract_audio_features(file_path, sr=22050, max_length=200):
    try:
        y, sr = librosa.load(file_path, sr=sr)
        y = librosa.util.normalize(y)
        
        # Extract features
        mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=13)
        spectral_centroid = librosa.feature.spectral_centroid(y=y, sr=sr)
        
        # Use zeros for chroma to avoid potential errors
        chroma_shape = (12, mfccs.shape[1])
        chroma = np.zeros(chroma_shape)
        
        zero_crossing_rate = librosa.feature.zero_crossing_rate(y)
        spectral_rolloff = librosa.feature.spectral_rolloff(y=y, sr=sr)
        spectral_bandwidth = librosa.feature.spectral_bandwidth(y=y, sr=sr)

        # Stack features
        features = np.vstack([
            mfccs, spectral_centroid, chroma,
            zero_crossing_rate, spectral_rolloff, spectral_bandwidth
        ]).T

        # Normalize
        features = (features - np.mean(features, axis=0)) / (np.std(features, axis=0) + 1e-8)

        # Pad or trim
        if features.shape[0] < max_length:
            pad_width = ((0, max_length - features.shape[0]), (0, 0))
            features = np.pad(features, pad_width, mode='constant')
        else:
            features = features[:max_length, :]
        return features
    except Exception as e:
        print(f"Error processing {file_path}: {str(e)}")
        return np.zeros((max_length, 29))

def predict_murmur_characteristics(model_path, encoder_path, audio_files, original_locations=None):
    # Load model
    model = load_model(model_path)

    # Load label encoders
    with open(encoder_path, 'rb') as f:
        label_encoders = pickle.load(f)

    # Process audio files for each location
    features = []
    for loc in ['AV', 'PV', 'TV', 'MV']:
        if loc in audio_files:
            feat = extract_audio_features(audio_files[loc])
            features.append(feat)
        else:
            features.append(np.zeros((200, 29)))

    # Combine features
    patient_features = np.concatenate(features, axis=1)

    # Add batch dimension
    X = np.expand_dims(patient_features, axis=0)

    # Make prediction
    predictions = model.predict(X)

    # Process results
    results = {}
    for i, (label_name, encoder) in enumerate(label_encoders.items()):
        pred_idx = np.argmax(predictions[i][0])
        pred_class = encoder.classes_[pred_idx]
        pred_prob = float(predictions[i][0][pred_idx])
        
        # For murmur locations, include original & simplified versions if provided
        if label_name == 'Murmur_locations' and original_locations:
            results[label_name] = {
                'prediction': pred_class,
                'original_format': original_locations,
                'simplified_format': simplify_murmur_location(original_locations),
                'probability': pred_prob,
                'all_probs': {
                    cls: float(predictions[i][0][j])
                    for j, cls in enumerate(encoder.classes_)
                }
            }
        else:
            results[label_name] = {
                'prediction': pred_class,
                'probability': pred_prob,
                'all_probs': {
                    cls: float(predictions[i][0][j])
                    for j, cls in enumerate(encoder.classes_)
                }
            }

    return results

# Example usage:
# audio_files = {
#     'AV': 'path/to/av_recording.wav',
#     'PV': 'path/to/pv_recording.wav',
#     'TV': 'path/to/tv_recording.wav',
#     'MV': 'path/to/mv_recording.wav',
# }
# results = predict_murmur_characteristics('final_model.h5', 'label_encoders.pkl', audio_files, 'AV+MV+TV')
"""

    # Save prediction script
    with open(os.path.join(output_dir, 'predict_murmur.py'), 'w') as f:
        f.write(prediction_script)

    print("\nAll done! Model training and evaluation complete.")
    print(f"Results saved to: {output_dir}")
    print("Murmur locations have been simplified to reduce overfitting.")


if __name__ == "__main__":
    main()