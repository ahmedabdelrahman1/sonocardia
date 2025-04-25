import os
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from sklearn.model_selection import train_test_split
import tensorflow as tf
from tensorflow.keras.models import Model, load_model
from tensorflow.keras.layers import Input, Conv1D, MaxPooling1D, LSTM, Dense, Dropout
from tensorflow.keras.layers import Bidirectional, Reshape
from tensorflow.keras.callbacks import EarlyStopping, ReduceLROnPlateau
from scipy.signal import butter, filtfilt
from tensorflow.keras.losses import MeanSquaredError, CategoricalCrossentropy

def read_annotation_file(file_path):
    """Read and parse the annotation file with beat types and sample numbers"""
    try:
        data = []
        with open(file_path, 'r') as f:
            for line in f:
                parts = line.strip().split()
                if len(parts) >= 3:
                    try:
                        time_str = parts[0]
                        sample_num = int(parts[1])
                        beat_type = parts[2]
                        data.append({
                            'Time': time_str,
                            'Sample': sample_num,
                            'Type': beat_type
                        })
                    except (ValueError, IndexError):
                        continue
        return pd.DataFrame(data) if data else None
    except Exception as e:
        print(f"Error reading annotation file {file_path}: {e}")
        return None

def read_ecg_data(file_path):
    """Read ECG data from CSV file"""
    try:
        df = pd.read_csv(file_path)
        df.columns = df.columns.str.replace("'", "").str.strip()
        
        # Find the correct column names
        lead1_col = None
        if 'MLII' in df.columns:
            lead1_col = 'MLII'
        elif 'ML2' in df.columns:
            lead1_col = 'ML2'
        
        # Find any V lead
        v_leads = [col for col in df.columns if col.startswith('V')]
        lead2_col = v_leads[0] if v_leads else None
        
        if not lead1_col or not lead2_col:
            print(f"Could not find required leads in {file_path}")
            print(f"Available columns: {df.columns.tolist()}")
            return None
            
        return df[['sample #', lead1_col, lead2_col]]
    except Exception as e:
        print(f"Error reading ECG file {file_path}: {e}")
        return None

def apply_bandpass_filter(data, lowcut=0.5, highcut=50.0, fs=360, order=5):
    """Apply bandpass filter to remove noise"""
    nyq = 0.5 * fs
    low = lowcut / nyq
    high = highcut / nyq
    b, a = butter(order, [low, high], btype='band')
    return filtfilt(b, a, data)

def create_beat_dataset(csv_files, txt_files, window_size=500):
    """Create dataset from annotated heartbeats"""
    X_data = []
    y_beat_types = []
    y_next_signals = []
    y_rr_intervals = []
    beat_type_map = None
    
    for csv_file in csv_files[:10]:  # Limit to 10 files for quicker processing
        base_name = os.path.basename(csv_file).split('.')[0]
        
        # Find matching annotation file
        annotation_file = None
        for txt_file in txt_files:
            if base_name in txt_file:
                annotation_file = txt_file
                break
                
        if not annotation_file:
            continue
            
        # Read data files
        ecg_data = read_ecg_data(csv_file)
        if ecg_data is None:
            continue
            
        annotations = read_annotation_file(annotation_file)
        if annotations is None or len(annotations) < 2:
            continue
            
        # Get column names
        lead1_col = [col for col in ecg_data.columns if col in ['MLII', 'ML2']][0]
        lead2_col = [col for col in ecg_data.columns if col.startswith('V')][0]
        
        # Preprocess ECG signals
        ecg_data[lead1_col] = apply_bandpass_filter(ecg_data[lead1_col].values)
        ecg_data[lead2_col] = apply_bandpass_filter(ecg_data[lead2_col].values)
        
        # Normalize signals
        for col in [lead1_col, lead2_col]:
            mean_val = np.mean(ecg_data[col])
            std_val = np.std(ecg_data[col])
            if std_val > 0:
                ecg_data[col] = (ecg_data[col] - mean_val) / std_val
        
        # Process annotations to get beat types and RR intervals
        half_window = window_size // 2
        
        # Filter common beat types
        common_types = ['N', 'V', '/', 'L', 'R', 'A', 'F']
        filtered_annotations = annotations[annotations['Type'].isin(common_types)].reset_index(drop=True)
        
        # Create beat type mapping if not already created
        if beat_type_map is None:
            unique_types = sorted(filtered_annotations['Type'].unique())
            beat_type_map = {beat_type: i for i, beat_type in enumerate(unique_types)}
        
        # Extract heartbeat windows
        for i in range(len(filtered_annotations) - 1):
            current_beat = filtered_annotations.iloc[i]
            next_beat = filtered_annotations.iloc[i + 1]
            
            # Get RR interval (time to next beat)
            rr_interval = (next_beat['Sample'] - current_beat['Sample']) / 360.0  # in seconds
            
            # Skip if RR interval is too short or too long
            if rr_interval < 0.2 or rr_interval > 2.0:
                continue
                
            # Get current beat window
            beat_center = current_beat['Sample']
            start_idx = max(0, beat_center - half_window)
            end_idx = min(len(ecg_data), beat_center + half_window)
            
            if end_idx - start_idx != window_size:
                continue
                
            # Extract the window
            lead1_signal = ecg_data[lead1_col].values[start_idx:end_idx]
            lead2_signal = ecg_data[lead2_col].values[start_idx:end_idx]
            beat_window = np.column_stack((lead1_signal, lead2_signal))
            
            # Extract next beat window (smaller window)
            next_center = next_beat['Sample']
            next_start = max(0, next_center - half_window//2)
            next_end = min(len(ecg_data), next_center + half_window//2)
            
            if next_end - next_start != window_size//2:
                continue
                
            next_lead1 = ecg_data[lead1_col].values[next_start:next_end]
            next_lead2 = ecg_data[lead2_col].values[next_start:next_end]
            next_window = np.column_stack((next_lead1, next_lead2))
            
            # Create one-hot encoding for beat type
            beat_type = next_beat['Type']
            if beat_type in beat_type_map:
                beat_type_idx = beat_type_map[beat_type]
                beat_type_onehot = np.zeros(len(beat_type_map))
                beat_type_onehot[beat_type_idx] = 1
                
                # Add to dataset
                X_data.append(beat_window)
                y_beat_types.append(beat_type_onehot)
                y_next_signals.append(next_window)
                y_rr_intervals.append(rr_interval)
    
    if not X_data:
        return None, None, None, None, None
        
    return (np.array(X_data), np.array(y_beat_types), 
            np.array(y_next_signals), np.array(y_rr_intervals), beat_type_map)

def build_model(input_shape, num_classes, output_signal_shape):
    """Build model for ECG prediction"""
    # Input layer
    inputs = Input(shape=input_shape)
    
    # Feature extraction
    x = Conv1D(64, kernel_size=15, activation='relu', padding='same')(inputs)
    x = MaxPooling1D(pool_size=2)(x)
    x = Conv1D(128, kernel_size=7, activation='relu', padding='same')(x)
    x = MaxPooling1D(pool_size=2)(x)
    
    # Temporal patterns
    x = Bidirectional(LSTM(128, return_sequences=True))(x)
    x = Dropout(0.3)(x)
    x = Bidirectional(LSTM(64))(x)
    x = Dropout(0.3)(x)
    
    # Beat type prediction branch
    beat_type_output = Dense(64, activation='relu')(x)
    beat_type_output = Dense(num_classes, activation='softmax', name='beat_type')(beat_type_output)
    
    # Signal prediction branch
    signal_output = Dense(128, activation='relu')(x)
    signal_output = Dense(output_signal_shape[0] * output_signal_shape[1])(signal_output)
    signal_output = Reshape(output_signal_shape, name='signal')(signal_output)
    
    # RR interval prediction branch
    rr_output = Dense(32, activation='relu')(x)
    rr_output = Dense(1, name='rr_interval')(rr_output)
    
    # Create model
    model = Model(inputs=inputs, outputs=[beat_type_output, signal_output, rr_output])
    
    # Compile model with explicit loss function objects instead of strings
    from tensorflow.keras.losses import MeanSquaredError, CategoricalCrossentropy
    
    model.compile(
        optimizer='adam',
        loss={
            'beat_type': CategoricalCrossentropy(),
            'signal': MeanSquaredError(),
            'rr_interval': MeanSquaredError()
        },
        metrics={
            'beat_type': 'accuracy',
            'signal': 'mae',
            'rr_interval': 'mae'
        }
    )
    
    return model
def analyze_beat_sequence(predictions_df, window_size=10, step_size=5):
    """
    Analyze sequences of consecutive beat predictions to detect arrhythmia patterns.
    
    Args:
        predictions_df: DataFrame of beat-by-beat predictions
        window_size: Number of consecutive beats to analyze
        step_size: How many beats to slide window forward
        
    Returns:
        List of sequence features for arrhythmia detection
    """
    sequence_features = []
    
    # Process in sliding windows
    for i in range(0, len(predictions_df) - window_size + 1, step_size):
        window = predictions_df.iloc[i:i+window_size]
        
        # Extract beat types and intervals in this window
        beat_types = window['predicted_beat_type'].tolist()
        rr_intervals = window['predicted_rr_interval'].tolist()
        positions = window['sample_position'].tolist()
        confidence_values = window['confidence'].tolist()
        
        # Calculate beat type counts
        beat_counts = {}
        for beat_type in beat_types:
            beat_counts[beat_type] = beat_counts.get(beat_type, 0) + 1
        
        # Calculate RR interval statistics
        rr_mean = np.mean(rr_intervals)
        rr_std = np.std(rr_intervals)
        rr_variation = rr_std / rr_mean if rr_mean > 0 else 0
        
        # Find max consecutive runs of each beat type
        consecutive_runs = {}
        for beat_type in set(beat_types):
            max_run = find_max_consecutive(beat_types, beat_type)
            consecutive_runs[f"consecutive_{beat_type}"] = max_run
        
        # Create feature dictionary for this window
        feature = {
            'start_pos': positions[0],
            'end_pos': positions[-1],
            'avg_confidence': np.mean(confidence_values),
            'rr_mean': rr_mean,
            'rr_std': rr_std,
            'rr_variation': rr_variation,
        }
        
        # Add beat counts and runs
        for beat_type, count in beat_counts.items():
            feature[f'count_{beat_type}'] = count
            feature[f'percent_{beat_type}'] = count / window_size
        
        # Add consecutive runs
        feature.update(consecutive_runs)
        
        sequence_features.append(feature)
    
    return sequence_features

def find_max_consecutive(beat_types, target_type):
    """Find the longest run of consecutive beats of a given type"""
    max_run = 0
    current_run = 0
    
    for beat in beat_types:
        if beat == target_type:
            current_run += 1
            max_run = max(max_run, current_run)
        else:
            current_run = 0
            
    return max_run
def detect_arrhythmias(sequence_features):
    """
    Apply clinical rules to detect arrhythmias from sequence features.
    
    Args:
        sequence_features: List of dictionaries with sequence analysis features
        
    Returns:
        List of arrhythmia detections with confidence and severity
    """
    arrhythmia_results = []
    
    for features in sequence_features:
        arrhythmias = []
        
        # Rule 1: Ventricular Tachycardia - 3+ consecutive PVCs
        if features.get('consecutive_V', 0) >= 3:
            arrhythmias.append({
                'type': 'Ventricular Tachycardia',
                'confidence': min(0.7 + features.get('consecutive_V', 0) * 0.05, 0.95),
                'severity': 'HIGH',
                'action': 'SEEK EMERGENCY CARE IMMEDIATELY',
                'description': 'A rapid heart rhythm originating from the ventricles, characterized by 3 or more consecutive ventricular beats.'
            })
        
        # Rule 2: Atrial Fibrillation indicators
        if features.get('rr_variation', 0) > 0.1 and features.get('percent_A', 0) > 0.2:
            arrhythmias.append({
                'type': 'Possible Atrial Fibrillation',
                'confidence': min(features.get('rr_variation', 0) * 3, 0.9),
                'severity': 'MEDIUM',
                'action': 'CONSULT DOCTOR SOON',
                'description': 'An irregular heart rhythm with variable RR intervals and presence of atrial premature beats.'
            })
        
        # Rule 3: Frequent PVCs
        if features.get('percent_V', 0) >= 0.1 and features.get('consecutive_V', 0) < 3:
            arrhythmias.append({
                'type': 'Frequent PVCs',
                'confidence': min(features.get('percent_V', 0) * 3, 0.9),
                'severity': 'LOW',
                'action': 'MONITOR AND DISCUSS WITH DOCTOR',
                'description': 'Multiple premature ventricular contractions (PVCs) that may indicate increased cardiac irritability.'
            })
        
        # Rule 4: Ventricular Bigeminy - alternating pattern of normal and PVC
        if alternating_pattern(features):
            arrhythmias.append({
                'type': 'Possible Ventricular Bigeminy',
                'confidence': 0.8,
                'severity': 'MEDIUM',
                'action': 'CONSULT DOCTOR',
                'description': 'A pattern where every other beat is a PVC, creating an alternating pattern of normal and premature beats.'
            })
        
        # Rule 5: Bradycardia (slow heart rate)
        if features.get('rr_mean', 0) > 1.2:  # Less than 50 bpm
            arrhythmias.append({
                'type': 'Bradycardia',
                'confidence': min((features.get('rr_mean', 0) - 1.0) * 2, 0.95),
                'severity': 'MEDIUM' if features.get('rr_mean', 0) > 1.5 else 'LOW',
                'action': 'CONSULT DOCTOR',
                'description': 'Abnormally slow heart rate, which may cause dizziness, fatigue, or fainting.'
            })
        
        # Rule 6: Tachycardia (fast heart rate)
        if features.get('rr_mean', 0) < 0.6 and features.get('percent_N', 0) > 0.7:  # More than 100 bpm
            arrhythmias.append({
                'type': 'Sinus Tachycardia',
                'confidence': min((0.6 - features.get('rr_mean', 0)) * 5, 0.95),
                'severity': 'LOW',
                'action': 'MONITOR AND REST',
                'description': 'Abnormally fast heart rate, which may be normal during exercise or stress.'
            })
        
        if arrhythmias:
            result = {
                'start_position': features['start_pos'],
                'end_position': features['end_pos'],
                'arrhythmias': arrhythmias
            }
            arrhythmia_results.append(result)
    
    return arrhythmia_results

def alternating_pattern(features):
    """Check if the pattern suggests bigeminy (alternating normal and PVC beats)"""
    if features.get('count_N', 0) > 3 and features.get('count_V', 0) > 3:
        if abs(features.get('count_N', 0) - features.get('count_V', 0)) <= 2:
            # Roughly equal counts of N and V beats suggests alternating pattern
            return features.get('consecutive_N', 0) <= 2 and features.get('consecutive_V', 0) <= 2
    return False
def generate_enhanced_report(predictions_df, arrhythmia_results, output_file):
    """
    Generate a comprehensive report with both beat predictions and arrhythmia detections.
    
    Args:
        predictions_df: DataFrame of beat-by-beat predictions
        arrhythmia_results: List of detected arrhythmias with metadata
        output_file: Path to save the report
    """
    with open(output_file, 'w') as f:
        f.write("ECG ANALYSIS REPORT\n")
        f.write("=" * 50 + "\n\n")
        
        # 1. Summary statistics
        f.write("SUMMARY STATISTICS\n")
        f.write("-" * 30 + "\n")
        
        # Beat type distribution
        beat_counts = predictions_df['predicted_beat_type'].value_counts()
        total_beats = len(predictions_df)
        f.write("Beat Type Distribution:\n")
        for beat_type, count in beat_counts.items():
            f.write(f"  {beat_type}: {count} ({count/total_beats*100:.1f}%)\n")
        
        # Average heart rate
        avg_rr = predictions_df['predicted_rr_interval'].mean()
        heart_rate = 60 / avg_rr if avg_rr > 0 else 0
        f.write(f"\nAverage Heart Rate: {heart_rate:.1f} bpm\n")
        f.write(f"Average RR Interval: {avg_rr:.3f} seconds\n")
        
        # RR interval variability
        rr_std = predictions_df['predicted_rr_interval'].std()
        f.write(f"RR Interval Variability: {rr_std:.3f} seconds\n")
        
        # 2. Arrhythmia Detections
        f.write("\nARRHYTHMIA DETECTIONS\n")
        f.write("-" * 30 + "\n")
        
        if not arrhythmia_results:
            f.write("No arrhythmias detected.\n")
        else:
            for i, result in enumerate(arrhythmia_results):
                f.write(f"\nSequence {i+1} (Sample positions {result['start_position']} - {result['end_position']}):\n")
                
                for arrhythmia in result['arrhythmias']:
                    f.write(f"  * {arrhythmia['type']} (Confidence: {arrhythmia['confidence']:.2f})\n")
                    f.write(f"    Severity: {arrhythmia['severity']}\n")
                    f.write(f"    Action: {arrhythmia['action']}\n")
                    f.write(f"    Description: {arrhythmia['description']}\n")
                    f.write("\n")
        
        # 3. Clinical Interpretation
        f.write("\nCLINICAL INTERPRETATION\n")
        f.write("-" * 30 + "\n")
        
        # Determine overall assessment
        has_high_severity = any(
            any(a['severity'] == 'HIGH' for a in r['arrhythmias']) 
            for r in arrhythmia_results
        )
        
        has_medium_severity = any(
            any(a['severity'] == 'MEDIUM' for a in r['arrhythmias']) 
            for r in arrhythmia_results
        )
        
        # Overall assessment based on findings
        if has_high_severity:
            f.write("IMMEDIATE MEDICAL ATTENTION RECOMMENDED.\n")
            f.write("This ECG contains patterns that may indicate serious cardiac abnormalities.\n")
        elif has_medium_severity:
            f.write("MEDICAL CONSULTATION RECOMMENDED.\n")
            f.write("This ECG contains patterns that should be evaluated by a healthcare provider.\n")
        elif 'V' in beat_counts or 'A' in beat_counts:
            f.write("MONITORING RECOMMENDED.\n")
            f.write("This ECG contains some abnormal beats but no sustained dangerous arrhythmias.\n")
        else:
            f.write("NO URGENT CONCERNS IDENTIFIED.\n")
            f.write("This ECG appears predominantly normal, with regular rhythm and no dangerous patterns.\n")
        
        f.write("\nDISCLAIMER: This is an automated analysis and does not replace professional medical diagnosis.\n")
        f.write("Always consult with a healthcare provider for proper interpretation of ECG results.\n")
    
    print(f"Enhanced report saved to {output_file}")
def detect_and_report_arrhythmias(predictions_df, output_prefix):
    """
    Complete pipeline that takes beat predictions and runs arrhythmia detection
    
    Args:
        predictions_df: DataFrame of beat-by-beat predictions
        output_prefix: Prefix for output files
        
    Returns:
        Dictionary with arrhythmia detection results
    """
    # 1. Create sequence features from predictions
    sequence_features = analyze_beat_sequence(predictions_df)
    
    # 2. Detect arrhythmias using rules
    arrhythmia_results = detect_arrhythmias(sequence_features)
    
    # 3. Save arrhythmia detections to CSV
    arrhythmia_data = []
    for result in arrhythmia_results:
        for arrhythmia in result['arrhythmias']:
            arrhythmia_data.append({
                'start_position': result['start_position'],
                'end_position': result['end_position'],
                'arrhythmia_type': arrhythmia['type'],
                'confidence': arrhythmia['confidence'],
                'severity': arrhythmia['severity'],
                'action': arrhythmia['action']
            })
    
    # Save arrhythmia detections if any were found
    if arrhythmia_data:
        arrhythmia_df = pd.DataFrame(arrhythmia_data)
        arrhythmia_df.to_csv(f"{output_prefix}_arrhythmias.csv", index=False)
        print(f"Arrhythmia detections saved to {output_prefix}_arrhythmias.csv")
    
    # 4. Generate comprehensive report
    report_file = f"{output_prefix}_enhanced_report.txt"
    generate_enhanced_report(predictions_df, arrhythmia_results, report_file)
    
    return {
        'sequence_features': sequence_features,
        'arrhythmia_results': arrhythmia_results
    }

def plot_results(model, X_test, y_beat_test, y_signal_test, y_rr_test, beat_map, num_samples=3):
    """Plot prediction results"""
    # Get inverse mapping
    inv_beat_map = {v: k for k, v in beat_map.items()}
    
    for i in range(min(num_samples, len(X_test))):
        # Get a random sample
        idx = np.random.randint(0, len(X_test))
        x = X_test[idx:idx+1]
        
        # Make prediction
        y_beat_pred, y_signal_pred, y_rr_pred = model.predict(x, verbose=0)
        
        # Get actual values
        true_beat = np.argmax(y_beat_test[idx])
        pred_beat = np.argmax(y_beat_pred[0])
        true_beat_label = inv_beat_map[true_beat]
        pred_beat_label = inv_beat_map[pred_beat]
        
        true_rr = y_rr_test[idx]
        pred_rr = y_rr_pred[0][0]
        
        # Create figure
        fig, axs = plt.subplots(3, 1, figsize=(15, 12))
        
        # Plot input signal
        axs[0].plot(x[0, :, 0], label='MLII Input')
        axs[0].plot(x[0, :, 1], label='V Lead Input')
        axs[0].set_title('Input ECG Signal')
        axs[0].legend()
        axs[0].grid(True)
        
        # Plot true vs predicted next signal
        axs[1].plot(y_signal_test[idx, :, 0], 'g-', label='True Next Signal (MLII)')
        axs[1].plot(y_signal_pred[0, :, 0], 'r--', label='Predicted Next Signal (MLII)')
        axs[1].set_title('True vs Predicted Next Signal')
        axs[1].legend()
        axs[1].grid(True)
        
        # Show beat type and RR interval predictions
        axs[2].axis('off')
        axs[2].text(0.1, 0.7, f"True Beat Type: {true_beat_label}", fontsize=14)
        axs[2].text(0.1, 0.5, f"Predicted Beat Type: {pred_beat_label}", fontsize=14)
        axs[2].text(0.1, 0.3, f"True RR Interval: {true_rr:.3f} seconds", fontsize=14)
        axs[2].text(0.1, 0.1, f"Predicted RR Interval: {pred_rr:.3f} seconds", fontsize=14)
        
        plt.tight_layout()
        plt.savefig(f'ecg_prediction_sample_{i+1}.png')
        plt.show()

def predict_with_model(model, ecg_data, beat_type_map, window_size=500):
    """
    Make predictions using the trained model
    
    Parameters:
    - model: Trained model
    - ecg_data: DataFrame with ECG data (should have 'sample #', MLII/ML2, and V columns)
    - beat_type_map: Dictionary mapping beat types to indices
    - window_size: Size of the ECG window (default 500 samples)
    
    Returns:
    - Dictionary of prediction results
    """
    # Get column names
    lead1_col = [col for col in ecg_data.columns if col in ['MLII', 'ML2']][0]
    lead2_col = [col for col in ecg_data.columns if col.startswith('V')][0]
    
    # Preprocess signals
    filtered_lead1 = apply_bandpass_filter(ecg_data[lead1_col].values)
    filtered_lead2 = apply_bandpass_filter(ecg_data[lead2_col].values)
    
    # Normalize signals
    mean1, std1 = np.mean(filtered_lead1), np.std(filtered_lead1)
    mean2, std2 = np.mean(filtered_lead2), np.std(filtered_lead2)
    
    if std1 > 0 and std2 > 0:
        normalized_lead1 = (filtered_lead1 - mean1) / std1
        normalized_lead2 = (filtered_lead2 - mean2) / std2
    else:
        print("Warning: Standard deviation is zero, skipping normalization")
        normalized_lead1 = filtered_lead1
        normalized_lead2 = filtered_lead2
    
    # Create prediction windows (non-overlapping windows for demonstration)
    half_window = window_size // 2
    results = []
    
    # Choose some sample points to make predictions on
    # For demonstration, pick 5 evenly spaced points along the signal
    sample_points = np.linspace(half_window, len(ecg_data) - half_window - 1, 5, dtype=int)
    
    # Inverse beat type mapping
    inv_beat_map = {v: k for k, v in beat_type_map.items()}
    
    for point in sample_points:
        start_idx = point - half_window
        end_idx = point + half_window
        
        # Extract the window
        lead1_signal = normalized_lead1[start_idx:end_idx]
        lead2_signal = normalized_lead2[start_idx:end_idx]
        
        # Make sure window is the right size
        if len(lead1_signal) != window_size or len(lead2_signal) != window_size:
            continue
            
        # Stack the leads
        beat_window = np.column_stack((lead1_signal, lead2_signal))
        
        # Add batch dimension
        X = np.expand_dims(beat_window, axis=0)
        
        # Make prediction
        beat_pred, signal_pred, rr_pred = model.predict(X, verbose=0)
        
        # Interpret results
        pred_beat_idx = np.argmax(beat_pred[0])
        pred_beat_type = inv_beat_map[pred_beat_idx]
        pred_rr = rr_pred[0][0]
        
        # Store result
        results.append({
            'sample_position': point,
            'predicted_beat_type': pred_beat_type,
            'predicted_rr_interval': pred_rr,
            'confidence': float(beat_pred[0][pred_beat_idx]),
            'input_window': beat_window,
            'predicted_next_signal': signal_pred[0]
        })
    
    return results

def predict_and_save_to_file(model_path, ecg_file_path, beat_type_map, output_file='ecg_predictions.csv', num_predictions=50):
    """
    Load a trained model and make predictions on a new ECG file, saving results to a CSV file
    
    Parameters:
    - model_path: Path to the saved model
    - ecg_file_path: Path to a new ECG CSV file
    - beat_type_map: Beat type mapping dictionary
    - output_file: Path to save the predictions CSV
    - num_predictions: Number of predictions to make
    """
    try:
        # Load the model - using explicit custom_objects for the loss functions
        from tensorflow.keras.losses import MeanSquaredError, CategoricalCrossentropy
        
        model = tf.keras.models.load_model(
            model_path,
            custom_objects={
                'MeanSquaredError': MeanSquaredError,
                'CategoricalCrossentropy': CategoricalCrossentropy
            }
        )
        
        # Load ECG data
        ecg_data = read_ecg_data(ecg_file_path)
        if ecg_data is None:
            print(f"Failed to load ECG data from {ecg_file_path}")
            return
        
        # Preprocess signals
        window_size = 500
        lead1_col = [col for col in ecg_data.columns if col in ['MLII', 'ML2']][0]
        lead2_col = [col for col in ecg_data.columns if col.startswith('V')][0]
        
        filtered_lead1 = apply_bandpass_filter(ecg_data[lead1_col].values)
        filtered_lead2 = apply_bandpass_filter(ecg_data[lead2_col].values)
        
        # Normalize signals
        mean1, std1 = np.mean(filtered_lead1), np.std(filtered_lead1)
        mean2, std2 = np.mean(filtered_lead2), np.std(filtered_lead2)
        
        if std1 > 0 and std2 > 0:
            normalized_lead1 = (filtered_lead1 - mean1) / std1
            normalized_lead2 = (filtered_lead2 - mean2) / std2
        else:
            print("Warning: Standard deviation is zero, skipping normalization")
            normalized_lead1 = filtered_lead1
            normalized_lead2 = filtered_lead2
        
        # Create prediction windows at evenly spaced intervals
        half_window = window_size // 2
        data_length = len(ecg_data)
        usable_length = data_length - window_size
        
        # Choose sample points evenly spaced throughout the record
        sample_points = np.linspace(
            half_window, 
            data_length - half_window - 1, 
            num_predictions, 
            dtype=int
        )
        
        # Inverse beat type mapping
        inv_beat_map = {v: k for k, v in beat_type_map.items()}
        
        # Create a list to store predictions
        predictions = []
        
        for i, point in enumerate(sample_points):
            start_idx = point - half_window
            end_idx = point + half_window
            
            # Extract the window
            lead1_signal = normalized_lead1[start_idx:end_idx]
            lead2_signal = normalized_lead2[start_idx:end_idx]
            
            # Make sure window is the right size
            if len(lead1_signal) != window_size or len(lead2_signal) != window_size:
                continue
                
            # Stack the leads
            beat_window = np.column_stack((lead1_signal, lead2_signal))
            
            # Add batch dimension
            X = np.expand_dims(beat_window, axis=0)
            
            # Make prediction
            beat_pred, signal_pred, rr_pred = model.predict(X, verbose=0)
            
            # Interpret results
            pred_beat_idx = np.argmax(beat_pred[0])
            pred_beat_type = inv_beat_map[pred_beat_idx]
            pred_confidence = float(beat_pred[0][pred_beat_idx])
            pred_rr = float(rr_pred[0][0])
            sample_number = int(ecg_data['sample #'].iloc[point])
            
            # Store prediction
            predictions.append({
                'prediction_number': i + 1,
                'sample_position': point,
                'sample_number': sample_number,
                'predicted_beat_type': pred_beat_type,
                'confidence': pred_confidence,
                'predicted_rr_interval': pred_rr
            })
        
        # Save predictions to CSV
        predictions_df = pd.DataFrame(predictions)
        predictions_df.to_csv(output_file, index=False)
        
        # Print a summary of beat type distribution
        beat_type_counts = predictions_df['predicted_beat_type'].value_counts()
        print(f"\nBeat Type Distribution in {num_predictions} predictions:")
        for beat_type, count in beat_type_counts.items():
            print(f"  {beat_type}: {count} ({count/num_predictions*100:.1f}%)")
        
        print(f"\nPredictions saved to {output_file}")
        
        return predictions_df
        
    except Exception as e:
        print(f"Error in predict_and_save_to_file: {e}")
        import traceback
        traceback.print_exc()
        return None

def save_beat_type_map(beat_type_map, file_path='beat_type_map.json'):
    """Save beat type mapping to a JSON file"""
    import json
    with open(file_path, 'w') as f:
        json.dump(beat_type_map, f)
    print(f"Beat type mapping saved to {file_path}")

def main():
    # Set paths
    extract_folder = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\arrhythmia prediction\mitbih_database"
    
    # Find all CSV and annotation files
    csv_files = [os.path.join(extract_folder, f) for f in os.listdir(extract_folder) 
                 if f.endswith('.csv')]
    txt_files = [os.path.join(extract_folder, f) for f in os.listdir(extract_folder) 
                 if f.endswith('.txt')]
    
    print(f"Found {len(csv_files)} CSV files and {len(txt_files)} annotation files.")
    
    # Create dataset from the files
    print("Creating dataset from ECG records...")
    X_data, y_beat_types, y_next_signals, y_rr_intervals, beat_type_map = create_beat_dataset(
        csv_files, txt_files)
    
    if X_data is None or len(X_data) == 0:
        print("Failed to create dataset. Check file paths and data formats.")
        return
    
    print(f"Dataset created with {len(X_data)} samples.")
    print(f"Beat type mapping: {beat_type_map}")
    
    # Save the beat type mapping for future use
    save_beat_type_map(beat_type_map)
    
    # Split data into training, validation, and test sets
    X_train, X_temp, y_beat_train, y_beat_temp, y_signal_train, y_signal_temp, y_rr_train, y_rr_temp = train_test_split(
        X_data, y_beat_types, y_next_signals, y_rr_intervals, test_size=0.3, random_state=42)
    
    X_val, X_test, y_beat_val, y_beat_test, y_signal_val, y_signal_test, y_rr_val, y_rr_test = train_test_split(
        X_temp, y_beat_temp, y_signal_temp, y_rr_temp, test_size=0.5, random_state=42)
    
    print(f"Training set: {len(X_train)} samples")
    print(f"Validation set: {len(X_val)} samples")
    print(f"Test set: {len(X_test)} samples")
    
    # Build model
    input_shape = X_train.shape[1:]  # (window_size, 2)
    num_classes = len(beat_type_map)
    output_signal_shape = y_signal_train.shape[1:]  # (window_size/2, 2)
    
    print("Building model...")
    model = build_model(input_shape, num_classes, output_signal_shape)
    model.summary()
    
    # Define callbacks for training
    early_stopping = EarlyStopping(
        monitor='val_beat_type_accuracy', 
        patience=10, 
        restore_best_weights=True,
        mode='max'
    )
    
    reduce_lr = ReduceLROnPlateau(
        monitor='val_loss', 
        factor=0.2, 
        patience=5, 
        min_lr=1e-6
    )
    
    # Train the model
    print("Training model...")
    history = model.fit(
        X_train, 
        {
            'beat_type': y_beat_train,
            'signal': y_signal_train,
            'rr_interval': y_rr_train
        },
        validation_data=(
            X_val, 
            {
                'beat_type': y_beat_val,
                'signal': y_signal_val,
                'rr_interval': y_rr_val
            }
        ),
        epochs=30,
        batch_size=32,
        callbacks=[early_stopping, reduce_lr]
    )
    
    # Save the model
    model_path = 'ecg_prediction_model.h5'
    model.save(model_path)
    print(f"Model saved to {model_path}")
    
    # Evaluate on test set
    print("Evaluating model on test set...")
    test_results = model.evaluate(
        X_test, 
        {
            'beat_type': y_beat_test,
            'signal': y_signal_test,
            'rr_interval': y_rr_test
        },
        verbose=1
    )
    
    print("Test results:")
    metric_names = ['loss', 'beat_type_loss', 'signal_loss', 'rr_interval_loss', 
                   'beat_type_accuracy', 'signal_mae', 'rr_interval_mae']
    for i, metric in enumerate(metric_names):
        print(f"{metric}: {test_results[i]:.4f}")
    
    # Plot training history
    plt.figure(figsize=(15, 10))
    
    plt.subplot(2, 2, 1)
    plt.plot(history.history['beat_type_accuracy'])
    plt.plot(history.history['val_beat_type_accuracy'])
    plt.title('Beat Type Accuracy')
    plt.xlabel('Epoch')
    plt.ylabel('Accuracy')
    plt.legend(['Train', 'Validation'])
    
    plt.subplot(2, 2, 2)
    plt.plot(history.history['signal_mae'])
    plt.plot(history.history['val_signal_mae'])
    plt.title('Signal MAE')
    plt.xlabel('Epoch')
    plt.ylabel('MAE')
    plt.legend(['Train', 'Validation'])
    
    plt.subplot(2, 2, 3)
    plt.plot(history.history['rr_interval_mae'])
    plt.plot(history.history['val_rr_interval_mae'])
    plt.title('RR Interval MAE')
    plt.xlabel('Epoch')
    plt.ylabel('MAE')
    plt.legend(['Train', 'Validation'])
    
    plt.subplot(2, 2, 4)
    plt.plot(history.history['loss'])
    plt.plot(history.history['val_loss'])
    plt.title('Total Loss')
    plt.xlabel('Epoch')
    plt.ylabel('Loss')
    plt.legend(['Train', 'Validation'])
    
    plt.tight_layout()
    plt.savefig('training_history.png')
    plt.show()
    
    # Visualize predictions on test set
    print("Visualizing predictions...")
    plot_results(model, X_test, y_beat_test, y_signal_test, y_rr_test, beat_type_map, num_samples=3)
    
    # Process ECG files with both beat classification and arrhythmia detection
    print("\n==== Running Enhanced Analysis with Arrhythmia Detection ====\n")
    
    # Use a subset of files for analysis (you can change this)
    analysis_files = csv_files[:5]
    
    for i, csv_file in enumerate(analysis_files):
        filename = os.path.basename(csv_file).split('.')[0]
        output_csv = f'predictions_{filename}.csv'
        
        print(f"\nProcessing file {i+1}/{len(analysis_files)}: {filename}")
        
        # 1. First make beat-by-beat predictions
        predictions_df = predict_and_save_to_file(
            model_path, 
            csv_file, 
            beat_type_map,
            output_file=output_csv,
            num_predictions=50  # You can increase this for more comprehensive analysis
        )
        
        if predictions_df is not None:
            # 2. Run arrhythmia detection on the beat predictions
            arrhythmia_analysis = detect_and_report_arrhythmias(
                predictions_df, 
                output_prefix=f'analysis_{filename}'
            )
            
            # 3. Print a summary of findings
            arrhythmia_count = sum(len(r['arrhythmias']) for r in arrhythmia_analysis['arrhythmia_results'])
            
            if arrhythmia_count > 0:
                print(f"Found {arrhythmia_count} potential arrhythmias in {filename}")
                
                # Check for severity levels
                severity_counts = {'HIGH': 0, 'MEDIUM': 0, 'LOW': 0}
                for result in arrhythmia_analysis['arrhythmia_results']:
                    for arrhythmia in result['arrhythmias']:
                        severity_counts[arrhythmia['severity']] += 1
                
                # Print severity summary
                for severity, count in severity_counts.items():
                    if count > 0:
                        print(f"  - {severity} severity findings: {count}")
                
                # Special alert for high severity findings
                if severity_counts['HIGH'] > 0:
                    print("⚠️ ALERT: HIGH SEVERITY findings detected - immediate medical attention recommended")
            else:
                print(f"No arrhythmias detected in {filename}")
                
            # Generate basic report for backward compatibility
            with open(f'report_{filename}.txt', 'w') as f:
                f.write(f"ECG Prediction Report for {filename}\n")
                f.write("="*50 + "\n\n")
                
                # Add beat type distribution
                beat_counts = predictions_df['predicted_beat_type'].value_counts()
                f.write("Beat Type Distribution:\n")
                for beat_type, count in beat_counts.items():
                    f.write(f"  {beat_type}: {count} ({count/len(predictions_df)*100:.1f}%)\n")
                
                # Add average RR interval
                avg_rr = predictions_df['predicted_rr_interval'].mean()
                f.write(f"\nAverage RR Interval: {avg_rr:.3f} seconds\n")
                
                # Add average confidence
                avg_conf = predictions_df['confidence'].mean()
                f.write(f"Average Prediction Confidence: {avg_conf:.3f}\n")
                
                # Add arrhythmia summary if any were detected
                if arrhythmia_count > 0:
                    f.write("\nArrhythmia Findings Summary:\n")
                    f.write(f"Total potential arrhythmias: {arrhythmia_count}\n")
                    for severity, count in severity_counts.items():
                        if count > 0:
                            f.write(f"  {severity} severity: {count}\n")
                    f.write("\nSee enhanced report for details.\n")
            
            print(f"Basic report saved to report_{filename}.txt")
            print(f"Enhanced report saved to analysis_{filename}_enhanced_report.txt")

if __name__ == "__main__":
    main()
