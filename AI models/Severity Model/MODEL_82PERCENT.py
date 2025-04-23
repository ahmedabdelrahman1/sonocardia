import os
import librosa
import librosa.display
import numpy as np
import pandas as pd
import tensorflow as tf
import matplotlib.pyplot as plt
import seaborn as sns
from sklearn.model_selection import train_test_split, StratifiedKFold
from sklearn.metrics import classification_report, confusion_matrix, f1_score, precision_score, recall_score, roc_curve, auc, precision_recall_curve, average_precision_score
from tensorflow.keras.models import Sequential, Model
from tensorflow.keras.layers import Conv2D, MaxPooling2D, BatchNormalization
from tensorflow.keras.layers import Flatten, Dense, Dropout, Input
from tensorflow.keras.utils import to_categorical
from tensorflow.keras.callbacks import EarlyStopping, ReduceLROnPlateau, ModelCheckpoint
from tensorflow.keras.optimizers import Adam
from tensorflow.keras.applications import ResNet50
from imblearn.over_sampling import SMOTE
import pickle
import warnings
from datetime import datetime
warnings.filterwarnings('ignore')

# Improved feature extraction
def extract_audio_features(file_path, sr=22050, duration=5):
    # Load audio with fixed duration for consistency
    try:
        y, sr = librosa.load(file_path, sr=sr, duration=duration)
        y = librosa.util.normalize(y)
        
        # Extract multiple features
        features = {}
        
        # 1. MFCCs (with more coefficients)
        mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=20)
        features['mfccs'] = mfccs
        
        # 2. Spectral Centroid
        spectral_centroid = librosa.feature.spectral_centroid(y=y, sr=sr)[0]
        features['spectral_centroid'] = spectral_centroid
        
        # 3. Spectral Bandwidth
        spectral_bandwidth = librosa.feature.spectral_bandwidth(y=y, sr=sr)[0]
        features['spectral_bandwidth'] = spectral_bandwidth
        
        # 4. Zero Crossing Rate
        zero_crossing_rate = librosa.feature.zero_crossing_rate(y)[0]
        features['zero_crossing_rate'] = zero_crossing_rate
        
        # 5. Chroma Features
        chroma = librosa.feature.chroma_stft(y=y, sr=sr)
        features['chroma'] = chroma
        
        # 6. Root Mean Square Energy
        rms = librosa.feature.rms(y=y)[0]
        features['rms'] = rms
        
        # 7. Mel Spectrogram
        mel_spec = librosa.feature.melspectrogram(y=y, sr=sr)
        features['mel_spec'] = mel_spec
        
        return features
    except Exception as e:
        print(f"Error processing {file_path}: {e}")
        return None

# Process dataset
def process_dataset(audio_folder, csv_file, use_mel_spec=True):
    df = pd.read_csv(csv_file)
    X_mel_specs = []
    X_combined_features = []
    y_murmur = []  # Primary target (focus on murmur detection first)
    patient_ids = []
    file_paths = []
    
    print("Processing dataset...")
    
    skipped_files = 0
    processed_files = 0
    
    for _, row in df.iterrows():
        patient_id = str(row['Patient ID'])
        murmur = row['Murmur']
        
        patient_folder = os.path.join(audio_folder, patient_id)
        if os.path.exists(patient_folder):
            for file in os.listdir(patient_folder):
                if file.endswith(('.wav', '.mp3')):
                    file_path = os.path.join(patient_folder, file)
                    features = extract_audio_features(file_path)
                    
                    if features is None:
                        skipped_files += 1
                        continue
                    
                    # Use mel spectrogram as main feature for CNN
                    if use_mel_spec:
                        mel_spec = features['mel_spec']
                        # Convert to dB scale
                        mel_spec_db = librosa.power_to_db(mel_spec, ref=np.max)
                        # Resize to standardized dimensions
                        if mel_spec_db.shape[1] > 250:  # Truncate if too long
                            mel_spec_db = mel_spec_db[:, :250]
                        else:  # Pad if too short
                            pad_width = 250 - mel_spec_db.shape[1]
                            mel_spec_db = np.pad(mel_spec_db, ((0, 0), (0, pad_width)), mode='constant')
                        
                        X_mel_specs.append(mel_spec_db)
                    
                    # Create combined feature vector (for potential hybrid models)
                    combined_features = np.concatenate([
                        np.mean(features['mfccs'], axis=1),
                        np.mean(features['chroma'], axis=1),
                        [np.mean(features['spectral_centroid']), 
                         np.std(features['spectral_centroid']),
                         np.mean(features['spectral_bandwidth']), 
                         np.std(features['spectral_bandwidth']),
                         np.mean(features['zero_crossing_rate']),
                         np.std(features['zero_crossing_rate']),
                         np.mean(features['rms']),
                         np.std(features['rms'])]
                    ])
                    
                    X_combined_features.append(combined_features)
                    
                    # Map murmur label
                    if murmur == 'Present':
                        y_murmur.append(1)
                    elif murmur == 'Absent':
                        y_murmur.append(0)
                    else:  # Handle 'Unknown' or other values
                        y_murmur.append(2)
                    
                    patient_ids.append(patient_id)
                    file_paths.append(file_path)
                    processed_files += 1
                    
                    # Print progress feedback
                    if processed_files % 100 == 0:
                        print(f"Processed {processed_files} files...")
    
    print(f"Dataset processing complete. Processed {processed_files} files, skipped {skipped_files} files.")
    
    # Convert to numpy arrays
    if use_mel_spec:
        X_mel_specs = np.array(X_mel_specs)
        # Add channel dimension for CNN
        X_mel_specs = np.expand_dims(X_mel_specs, axis=-1)
    
    X_combined_features = np.array(X_combined_features)
    y_murmur = np.array(y_murmur)
    
    result_dict = {
        'X_mel_specs': X_mel_specs if use_mel_spec else None,
        'X_combined_features': X_combined_features,
        'y_murmur': y_murmur,
        'patient_ids': patient_ids,
        'file_paths': file_paths
    }
    
    return result_dict

# Build CNN model with attention mechanism
def build_cnn_model(input_shape, num_classes):
    inputs = Input(shape=input_shape)
    
    # First Conv Block
    x = Conv2D(32, (3, 3), activation='relu', padding='same')(inputs)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)
    x = Dropout(0.2)(x)
    
    # Second Conv Block
    x = Conv2D(64, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)
    x = Dropout(0.3)(x)
    
    # Third Conv Block
    x = Conv2D(128, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)
    x = Dropout(0.4)(x)
    
    # Fourth Conv Block
    x = Conv2D(256, (3, 3), activation='relu', padding='same')(x)
    x = BatchNormalization()(x)
    x = MaxPooling2D((2, 2))(x)
    
    # Flatten and Dense layers
    x = Flatten()(x)
    x = Dense(256, activation='relu')(x)
    x = BatchNormalization()(x)
    x = Dropout(0.5)(x)
    
    # Output layer
    outputs = Dense(num_classes, activation='softmax')(x)
    
    model = Model(inputs=inputs, outputs=outputs)
    model.compile(
        optimizer=Adam(learning_rate=0.001),
        loss='categorical_crossentropy',
        metrics=['accuracy', tf.keras.metrics.F1Score(average='macro')]
    )
    
    return model

# Build transfer learning model using ResNet50
def build_transfer_model(input_shape, num_classes):
    # Ensure correct input shape for ResNet
    if input_shape[2] == 1:  # If grayscale
        # Duplicate the channel 3 times for ResNet
        base_model = ResNet50(weights='imagenet', include_top=False, 
                             input_shape=(input_shape[0], input_shape[1], 3))
    else:
        base_model = ResNet50(weights='imagenet', include_top=False, 
                             input_shape=input_shape)
    
    # Freeze base model layers
    for layer in base_model.layers:
        layer.trainable = False
        
    x = base_model.output
    x = Flatten()(x)
    x = Dense(512, activation='relu')(x)
    x = BatchNormalization()(x)
    x = Dropout(0.5)(x)
    x = Dense(256, activation='relu')(x)
    x = BatchNormalization()(x)
    x = Dropout(0.5)(x)
    predictions = Dense(num_classes, activation='softmax')(x)
    
    model = Model(inputs=base_model.input, outputs=predictions)
    
    # Compile model
    model.compile(
        optimizer=Adam(learning_rate=0.0001),
        loss='categorical_crossentropy',
        metrics=['accuracy', tf.keras.metrics.F1Score(average='macro')]
    )
    
    return model

# Enhanced model evaluation function
def evaluate_model(model, X_test, y_test, class_names):
    """
    Comprehensive model evaluation with various metrics and visualizations
    """
    # Get predictions
    y_pred_prob = model.predict(X_test)
    y_pred = np.argmax(y_pred_prob, axis=1)
    y_true = np.argmax(y_test, axis=1)
    
    # Calculate metrics
    accuracy = np.mean(y_pred == y_true)
    f1 = f1_score(y_true, y_pred, average='macro')
    f1_per_class = f1_score(y_true, y_pred, average=None)
    precision = precision_score(y_true, y_pred, average='macro')
    recall = recall_score(y_true, y_pred, average='macro')
    
    # Print metrics
    print("\n===== MODEL EVALUATION =====")
    print(f"Accuracy: {accuracy*100:.2f}%")
    print(f"Macro F1 Score: {f1:.4f}")
    print(f"Precision: {precision:.4f}")
    print(f"Recall: {recall:.4f}")
    
    # Classification report
    print("\nClassification Report:")
    print(classification_report(y_true, y_pred, target_names=class_names))
    
    # Per-class metrics
    print("\nPer-Class F1 Scores:")
    for i, class_name in enumerate(class_names):
        print(f"  {class_name}: {f1_per_class[i]:.4f}")
    
    # Confusion matrix
    plt.figure(figsize=(10, 8))
    cm = confusion_matrix(y_true, y_pred)
    sns.heatmap(cm, annot=True, fmt='d', cmap='Blues', xticklabels=class_names, yticklabels=class_names)
    plt.title('Confusion Matrix')
    plt.ylabel('True Label')
    plt.xlabel('Predicted Label')
    plt.tight_layout()
    plt.savefig('confusion_matrix.png')
    plt.show()
    
    # ROC curve and AUC (for each class)
    plt.figure(figsize=(12, 8))
    
    # For multiclass, calculate ROC curve for each class
    if len(class_names) > 2:
        for i, class_name in enumerate(class_names):
            # Get probability for this class
            y_score = y_pred_prob[:, i]
            # Convert true labels to binary for this class
            y_true_binary = (y_true == i).astype(int)
            
            # Calculate ROC curve
            fpr, tpr, _ = roc_curve(y_true_binary, y_score)
            roc_auc = auc(fpr, tpr)
            
            # Plot ROC curve
            plt.plot(fpr, tpr, lw=2, label=f'{class_name} (AUC = {roc_auc:.4f})')
    
    else:  # Binary classification
        fpr, tpr, _ = roc_curve(y_true, y_pred_prob[:, 1])
        roc_auc = auc(fpr, tpr)
        plt.plot(fpr, tpr, lw=2, label=f'ROC curve (AUC = {roc_auc:.4f})')
    
    plt.plot([0, 1], [0, 1], 'k--', lw=2)
    plt.xlim([0.0, 1.0])
    plt.ylim([0.0, 1.05])
    plt.xlabel('False Positive Rate')
    plt.ylabel('True Positive Rate')
    plt.title('Receiver Operating Characteristic (ROC) Curves')
    plt.legend(loc="lower right")
    plt.savefig('roc_curves.png')
    plt.show()
    
    # Precision-Recall curves
    plt.figure(figsize=(12, 8))
    
    # For multiclass, calculate PR curve for each class
    if len(class_names) > 2:
        for i, class_name in enumerate(class_names):
            # Get probability for this class
            y_score = y_pred_prob[:, i]
            # Convert true labels to binary for this class
            y_true_binary = (y_true == i).astype(int)
            
            # Calculate PR curve
            precision_values, recall_values, _ = precision_recall_curve(y_true_binary, y_score)
            avg_precision = average_precision_score(y_true_binary, y_score)
            
            # Plot PR curve
            plt.plot(recall_values, precision_values, lw=2, 
                     label=f'{class_name} (AP = {avg_precision:.4f})')
    
    else:  # Binary classification
        precision_values, recall_values, _ = precision_recall_curve(y_true, y_pred_prob[:, 1])
        avg_precision = average_precision_score(y_true, y_pred_prob[:, 1])
        plt.plot(recall_values, precision_values, lw=2, 
                 label=f'PR curve (AP = {avg_precision:.4f})')
    
    plt.xlabel('Recall')
    plt.ylabel('Precision')
    plt.title('Precision-Recall Curves')
    plt.legend(loc="lower left")
    plt.savefig('pr_curves.png')
    plt.show()
    
    # Return metrics dictionary
    metrics_dict = {
        'accuracy': accuracy,
        'f1_score': f1,
        'precision': precision,
        'recall': recall,
        'f1_per_class': {class_name: score for class_name, score in zip(class_names, f1_per_class)}
    }
    
    return metrics_dict

# Cross-validation evaluation
def cross_validate_model(X, y, input_shape, num_classes, class_names, n_splits=5):
    """
    Perform k-fold cross-validation and return average metrics
    """
    skf = StratifiedKFold(n_splits=n_splits, shuffle=True, random_state=42)
    
    # Lists to store metrics for each fold
    accuracies = []
    f1_scores = []
    precisions = []
    recalls = []
    
    fold = 1
    
    # Get folds
    y_idx = np.argmax(y, axis=1) if len(y.shape) > 1 else y
    
    for train_idx, test_idx in skf.split(X, y_idx):
        print(f"\n===== Fold {fold}/{n_splits} =====")
        
        # Split data
        X_train, X_test = X[train_idx], X[test_idx]
        y_train, y_test = y[train_idx], y[test_idx]
        
        # Build and train model
        model = build_cnn_model(input_shape, num_classes)
        
        # Callbacks
        callbacks = [
            EarlyStopping(monitor='val_loss', patience=10, restore_best_weights=True),
            ReduceLROnPlateau(monitor='val_loss', factor=0.5, patience=5, min_lr=0.00001),
            ModelCheckpoint(f'model_fold_{fold}.h5', monitor='val_loss', save_best_only=True)
        ]
        
        # Train model
        history = model.fit(
            X_train, y_train,
            validation_data=(X_test, y_test),
            epochs=30,
            batch_size=32,
            callbacks=callbacks,
            verbose=1
        )
        
        # Evaluate model
        metrics = evaluate_model(model, X_test, y_test, class_names)
        
        # Store metrics
        accuracies.append(metrics['accuracy'])
        f1_scores.append(metrics['f1_score'])
        precisions.append(metrics['precision'])
        recalls.append(metrics['recall'])
        
        fold += 1
    
    # Calculate average metrics
    avg_accuracy = np.mean(accuracies)
    avg_f1 = np.mean(f1_scores)
    avg_precision = np.mean(precisions)
    avg_recall = np.mean(recalls)
    
    # Print average metrics
    print("\n===== Cross-Validation Results =====")
    print(f"Average Accuracy: {avg_accuracy*100:.2f}%")
    print(f"Average F1 Score: {avg_f1:.4f}")
    print(f"Average Precision: {avg_precision:.4f}")
    print(f"Average Recall: {avg_recall:.4f}")
    
    return {
        'accuracy': avg_accuracy,
        'f1_score': avg_f1,
        'precision': avg_precision,
        'recall': avg_recall
    }

# Main execution
def main():
    # Paths (Edit these based on your dataset)
    audio_folder = r"C:\Users\admin\OneDrive\Desktop\GRAD_PROJECT\Grad_Pro\AI models\Severity Model\balanced_data"
    csv_file = r"C:\Users\admin\OneDrive\Desktop\GRAD_PROJECT\Grad_Pro\AI models\Severity Model\balanced_data.csv"
    
    # Create results directory for output files
    results_dir = f"heart_sound_results_{datetime.now().strftime('%Y%m%d_%H%M%S')}"
    os.makedirs(results_dir, exist_ok=True)
    os.chdir(results_dir)
    
    # Load and process dataset
    dataset = process_dataset(audio_folder, csv_file)
    
    # Use mel spectrograms for CNN
    X = dataset['X_mel_specs']
    y = dataset['y_murmur']
    
    # Print dataset information
    print("\n===== Dataset Information =====")
    print(f"Dataset shape: {X.shape}")
    print(f"Number of classes: {len(np.unique(y))}")
    print(f"Class distribution: {np.unique(y, return_counts=True)}")
    
    # Save class distribution chart
    plt.figure(figsize=(10, 6))
    class_names = ['Absent', 'Present']
    class_counts = np.bincount(y)
    plt.bar(class_names, class_counts)
    plt.title('Class Distribution')
    plt.xlabel('Murmur Status')
    plt.ylabel('Count')
    plt.savefig('class_distribution.png')
    plt.show()
    
    # Convert to categorical (one-hot encoding)
    num_classes = len(np.unique(y))
    y_cat = to_categorical(y, num_classes=num_classes)
    
    # Check for class imbalance
    if np.min(np.bincount(y)) / np.max(np.bincount(y)) < 0.5:
        print("Warning: Dataset has significant class imbalance")
        
        # Optionally use SMOTE to balance classes
        # Uncommenting below would apply SMOTE - but only when using flattened features
        # smote = SMOTE(random_state=42)
        # X_flat = X.reshape(X.shape[0], -1)  # Flatten features for SMOTE
        # X_resampled, y_resampled = smote.fit_resample(X_flat, y)
        # X = X_resampled.reshape(-1, X.shape[1], X.shape[2], X.shape[3])  # Reshape back
        # y_cat = to_categorical(y_resampled, num_classes=num_classes)
    
    # Split data for main evaluation
    X_train, X_test, y_train, y_test = train_test_split(
        X, y_cat, test_size=0.2, random_state=42, stratify=y)
    
    # Setup callbacks for training
    callbacks = [
        EarlyStopping(monitor='val_loss', patience=15, restore_best_weights=True),
        ReduceLROnPlateau(monitor='val_loss', factor=0.5, patience=7, min_lr=0.00001),
        ModelCheckpoint('best_model.h5', monitor='val_loss', save_best_only=True)
    ]
    
    # Build model
    model = build_cnn_model(X_train.shape[1:], num_classes)
    
    # Print model summary
    model.summary()
    
    # Train model
    print("\n===== Training Model =====")
    history = model.fit(
        X_train, y_train,
        validation_data=(X_test, y_test),
        epochs=30,  # Using more epochs with early stopping
        batch_size=64,  # Smaller batch size for better generalization
        callbacks=callbacks,
        verbose=1
    )
    
    # Plot training history
    plt.figure(figsize=(15, 5))
    
    plt.subplot(1, 3, 1)
    plt.plot(history.history['accuracy'])
    plt.plot(history.history['val_accuracy'])
    plt.title('Model Accuracy')
    plt.ylabel('Accuracy')
    plt.xlabel('Epoch')
    plt.legend(['Train', 'Validation'], loc='lower right')
    
    plt.subplot(1, 3, 2)
    plt.plot(history.history['loss'])
    plt.plot(history.history['val_loss'])
    plt.title('Model Loss')
    plt.ylabel('Loss')
    plt.xlabel('Epoch')
    plt.legend(['Train', 'Validation'], loc='upper right')
    
    plt.subplot(1, 3, 3)
    plt.plot(history.history['f1_score'])
    plt.plot(history.history['val_f1_score'])
    plt.title('Model F1 Score')
    plt.ylabel('F1 Score')
    plt.xlabel('Epoch')
    plt.legend(['Train', 'Validation'], loc='lower right')
    
    plt.tight_layout()
    plt.savefig('training_history.png')
    plt.show()
    
    # Load best model for evaluation
    model = tf.keras.models.load_model('best_model.h5')
    
    # Evaluate best model
    class_names = ['Absent', 'Present']
    metrics = evaluate_model(model, X_test, y_test, class_names)
    
    # Optional: Run cross-validation
    print("\nRunning cross-validation...")
    cv_metrics = cross_validate_model(X, y_cat, X.shape[1:], num_classes, class_names, n_splits=5)
    
    # Save all metrics
    all_metrics = {
        'single_run': metrics,
        'cross_validation': cv_metrics
    }
    
    with open('evaluation_metrics.pkl', 'wb') as f:
        pickle.dump(all_metrics, f)
    
    # Save model and metadata
    model_info = {
        'class_mapping': {i: label for i, label in enumerate(class_names)},
        'input_shape': X.shape[1:],
        'model_architecture': 'CNN with BatchNorm and Dropout',
        'metrics': all_metrics
    }
    
    with open('model_info.pkl', 'wb') as f:
        pickle.dump(model_info, f)
    
    print(f"\nTraining and evaluation complete. Results saved to {results_dir}")

if __name__ == "__main__":
    main()