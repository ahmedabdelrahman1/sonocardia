import os
import zipfile
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from sklearn.model_selection import train_test_split
from tensorflow.keras.utils import to_categorical
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import Conv1D, MaxPooling1D, LSTM, Dense, Flatten, Dropout

# Change to your actual file path
extract_folder = r"C:\Users\Ahmed Abd El Rahman\Downloads\archive\mitbih_database"

csv_files = []
txt_files = []

for root, dirs, files in os.walk(extract_folder):
    for file in files:
        if file.endswith(".csv"):
            csv_files.append(os.path.join(root, file))
        elif file.endswith(".txt"):
            txt_files.append(os.path.join(root, file))

# Limit to 40 files
csv_files = csv_files[:40]
txt_files = txt_files[:40]

print(f"Using {len(csv_files)} ECG CSV files and {len(txt_files)} annotation files.")

# Add this after importing pandas
COLUMN_MAPPING = {
    'MLII': ['MLII', 'ML2', 'mlii', 'ML_II'],  # add possible variations
    'V1': ['V1', 'v1', 'V1.0', 'ECG_V1']       # add possible variations
}

def find_column_name(df, possible_names):
    """Find the first matching column name from a list of possibilities"""
    for name in possible_names:
        if name in df.columns:
            return name
    return None

def safe_read_annotations(file_path):
    cleaned_lines = []
    with open(file_path, "r") as file:
        for line in file:
            parts = line.strip().split()
            if len(parts) >= 3:
                cleaned_lines.append(parts[:3])
    df = pd.DataFrame(cleaned_lines, columns=["Time", "Sample", "Type"])
    df["Sample"] = pd.to_numeric(df["Sample"], errors="coerce")
    df.dropna(subset=["Sample"], inplace=True)
    df["Sample"] = df["Sample"].astype(int)
    return df

def extract_heartbeat_windows(data, sample_points, window_size=400):
    """Extract windows around each heartbeat annotation"""
    windows = []
    half_window = window_size // 2
    
    for sample in sample_points:
        start_idx = max(0, int(sample - half_window))
        end_idx = min(len(data), int(sample + half_window))
        
        if end_idx - start_idx == window_size:
            window = data[start_idx:end_idx]
            windows.append(window)
    
    return np.array(windows)

def normalize_signal(signal):
    """Normalize the signal using z-score normalization"""
    return (signal - np.mean(signal)) / np.std(signal)

combined_windows_mlii = []
combined_windows_v1 = []
combined_labels = []

for csv_file in csv_files:
    df = pd.read_csv(csv_file)
    df.columns = df.columns.str.replace("'", "").str.strip()
    
    print(f"Columns in {csv_file}:", df.columns.tolist())  # Debug print
    
    # Check if both required columns exist
    required_columns = ['MLII', 'V1']
    if not all(col in df.columns for col in required_columns):
        print(f"Skipping {csv_file} - Missing required columns. Available columns: {df.columns.tolist()}")
        continue
    
    # Normalize the signals
    df['MLII'] = normalize_signal(df['MLII'].values)
    df['V1'] = normalize_signal(df['V1'].values)
    
    # Construct the corresponding annotation file name
    annotation_file = csv_file.replace(".csv", "annotations.txt")
    if annotation_file in txt_files:
        try:
            annotations = safe_read_annotations(annotation_file)
            
            # Extract windows for each lead
            windows_mlii = extract_heartbeat_windows(df['MLII'].values, annotations['Sample'].values)
            windows_v1 = extract_heartbeat_windows(df['V1'].values, annotations['Sample'].values)
            
            # Only keep windows where both leads have complete data
            valid_windows = min(len(windows_mlii), len(windows_v1))
            if valid_windows > 0:
                combined_windows_mlii.extend(windows_mlii[:valid_windows])
                combined_windows_v1.extend(windows_v1[:valid_windows])
                combined_labels.extend(annotations['Type'].values[:valid_windows])
                
        except Exception as e:
            print(f"Skipping file {annotation_file} due to error: {e}")

# Convert to numpy arrays
X_mlii = np.array(combined_windows_mlii)
X_v1 = np.array(combined_windows_v1)
y = np.array(combined_labels)

print("Window shapes:", X_mlii.shape, X_v1.shape)
print("Labels shape:", y.shape)

# Combine both leads into single input array
X = np.stack([X_mlii, X_v1], axis=2)  # Shape: (samples, window_size, 2)

# Map string labels to numeric values and convert to one-hot encoding
label_map = {label: i for i, label in enumerate(np.unique(y))}
y_numeric = np.array([label_map[label] for label in y])
y_onehot = to_categorical(y_numeric)

# Split into training and testing sets
X_train, X_test, y_train, y_test = train_test_split(X, y_onehot, test_size=0.2, random_state=42)

print("Training Samples:", X_train.shape)
print("Testing Samples:", X_test.shape)

# Update the model to handle the new input shape
model = Sequential([
    Conv1D(64, kernel_size=3, activation="relu", padding="same", input_shape=(400, 2)),
    MaxPooling1D(pool_size=2),
    LSTM(50, return_sequences=True),
    Flatten(),
    Dense(128, activation="relu"),
    Dropout(0.3),
    Dense(y_onehot.shape[1], activation="softmax")
])

model.compile(optimizer="adam", loss="categorical_crossentropy", metrics=["accuracy"])

# Train the model
history = model.fit(X_train, y_train, epochs=3, batch_size=32, validation_data=(X_test, y_test))

# Evaluate the model on test data
test_loss, test_accuracy = model.evaluate(X_test, y_test, verbose=0)
print("\nModel Evaluation Metrics:")
print(f"Test Accuracy: {test_accuracy:.4f}")
print(f"Test Loss: {test_loss:.4f}")

# Plot training and validation accuracy over epochs
plt.figure(figsize=(12, 4))
plt.plot(history.history["accuracy"], label="Train Accuracy")
plt.plot(history.history["val_accuracy"], label="Validation Accuracy")
plt.xlabel("Epochs")
plt.ylabel("Accuracy")
plt.title("Model Training Performance")
plt.legend()
plt.show()

# Make predictions on the first 5 test samples
predictions = model.predict(X_test[:5])

for i, pred in enumerate(predictions):
    print(f"\nPatient {i+1} - Arrhythmia Risk Percentages:")
    for j, label in enumerate(label_map.keys()):
        print(f"{label}: {pred[j] * 100:.2f}%")
