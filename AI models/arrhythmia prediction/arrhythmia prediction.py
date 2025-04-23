import os
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from sklearn.model_selection import train_test_split
import tensorflow as tf
from tensorflow.keras.models import Model
from tensorflow.keras.layers import Input, Conv1D, MaxPooling1D, LSTM, Dense, Dropout
from tensorflow.keras.layers import Bidirectional, Reshape
from tensorflow.keras.callbacks import EarlyStopping, ReduceLROnPlateau
from scipy.signal import butter, filtfilt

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
    
    # Compile model
    model.compile(
        optimizer='adam',
        loss={
            'beat_type': 'categorical_crossentropy',
            'signal': 'mse',
            'rr_interval': 'mse'
        },
        metrics={
            'beat_type': 'accuracy',
            'signal': 'mae',
            'rr_interval': 'mae'
        }
    )
    
    return model

def plot_results(model, X_test, y_beat_test, y_signal_test, y_rr_test, beat_map, num_samples=3):
    """Plot prediction results"""
    # Get inverse mapping
    inv_beat_map = {v: k for k, v in beat_map.items()}
    
    for i in range(min(num_samples, len(X_test))):
        # Get a random sample
        idx = np.random.randint(0, len(X_test))
        x = X_test[idx:idx+1]
        
        # Make prediction
        y_beat_pred, y_signal_pred, y_rr_pred = model.predict(x)
        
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

def main():
    # Set paths
    extract_folder = r"C:\Users\Ahmed Abd El Rahman\Downloads\archive\mitbih_database"
    
    # Collect file paths
    csv_files = []
    txt_files = []
    
    for root, dirs, files in os.walk(extract_folder):
        for file in files:
            if file.endswith(".csv"):
                csv_files.append(os.path.join(root, file))
            elif file.endswith(".txt") or file.endswith(".atr") or "annotations" in file.lower():
                txt_files.append(os.path.join(root, file))
    
    print(f"Found {len(csv_files)} CSV files and {len(txt_files)} annotation files")
    
    # Create dataset
    print("Creating dataset from ECG records...")
    X, y_beat_types, y_signals, y_rr_intervals, beat_type_map = create_beat_dataset(csv_files, txt_files)
    
    if X is None:
        print("Failed to create dataset. Please check data files.")
        return
    
    print(f"Dataset created with {len(X)} samples")
    print(f"Input shape: {X.shape}")
    print(f"Beat types shape: {y_beat_types.shape}")
    print(f"Next signal shape: {y_signals.shape}")
    print(f"RR intervals shape: {y_rr_intervals.shape}")
    print(f"Beat type mapping: {beat_type_map}")
    
    # Split data
    X_train, X_test, y_beat_train, y_beat_test, y_signal_train, y_signal_test, y_rr_train, y_rr_test = train_test_split(
        X, y_beat_types, y_signals, y_rr_intervals, test_size=0.2, random_state=42)
    
    # Build model
    model = build_model(
        input_shape=(X.shape[1], X.shape[2]),
        num_classes=len(beat_type_map),
        output_signal_shape=(y_signals.shape[1], y_signals.shape[2])
    )
    
    # Define callbacks
    early_stopping = EarlyStopping(monitor='val_loss', patience=10, restore_best_weights=True)
    reduce_lr = ReduceLROnPlateau(monitor='val_loss', factor=0.5, patience=5, min_lr=0.00001)
    
    # Train model
    print("Training model...")
    history = model.fit(
        X_train,
        {
            'beat_type': y_beat_train,
            'signal': y_signal_train,
            'rr_interval': y_rr_train
        },
        validation_data=(
            X_test,
            {
                'beat_type': y_beat_test,
                'signal': y_signal_test,
                'rr_interval': y_rr_test
            }
        ),
        epochs=30,
        batch_size=32,
        callbacks=[early_stopping, reduce_lr]
    )
    
    # Evaluate model
    print("Evaluating model...")
    eval_results = model.evaluate(
        X_test,
        {
            'beat_type': y_beat_test,
            'signal': y_signal_test,
            'rr_interval': y_rr_test
        }
    )
    
    # Print evaluation results
    print("\nTest Results:")
    metrics = model.metrics_names
    for i, metric in enumerate(metrics):
        print(f"{metric}: {eval_results[i]:.4f}")
    
    # Plot loss curves
    plt.figure(figsize=(12, 6))
    plt.subplot(1, 2, 1)
    plt.plot(history.history['loss'], label='Training Loss')
    plt.plot(history.history['val_loss'], label='Validation Loss')
    plt.title('Total Loss')
    plt.xlabel('Epoch')
    plt.ylabel('Loss')
    plt.legend()
    
    plt.subplot(1, 2, 2)
    plt.plot(history.history['beat_type_accuracy'], label='Beat Type Accuracy')
    plt.plot(history.history['val_beat_type_accuracy'], label='Val Beat Type Accuracy')
    plt.title('Beat Type Classification Accuracy')
    plt.xlabel('Epoch')
    plt.ylabel('Accuracy')
    plt.legend()
    
    plt.tight_layout()
    plt.savefig('training_history.png')
    plt.show()
    
    # Plot example predictions
    plot_results(model, X_test, y_beat_test, y_signal_test, y_rr_test, beat_type_map)
    
    # Save model
    model.save('ecg_prediction_model.h5')
    print("Model saved to ecg_prediction_model.h5")

if __name__ == "__main__":
    main()