import os
import librosa
import librosa.display
import numpy as np
import pandas as pd
import tensorflow as tf
import matplotlib.pyplot as plt
from tqdm import tqdm  # Added for progress bars
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score
from xgboost import XGBClassifier
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import Conv2D, MaxPooling2D, Flatten, Dense, Dropout, LSTM
from tensorflow.keras.utils import to_categorical
from tensorflow.keras.preprocessing.sequence import pad_sequences

# Data Augmentation Functions
def augment_audio(y, sr):
    augmented_audios = []
    # Original
    augmented_audios.append(y)
    # Add noise
    noise = np.random.normal(0, 0.01, y.shape)
    augmented_audios.append(y + noise)
    # Time stretching
    stretched = librosa.effects.time_stretch(y, rate=0.8)
    augmented_audios.append(stretched[:len(y)])
    # Pitch shifting
    pitched = librosa.effects.pitch_shift(y, sr=sr, n_steps=2)
    augmented_audios.append(pitched)
    return augmented_audios

# Audio Loading and Preprocessing
def load_and_preprocess_audio(file_path, sr=22050, n_mfcc=13, max_length=200):
    y, sr = librosa.load(file_path, sr=sr)
    y = librosa.util.normalize(y)  # Normalize amplitude
    augmented_audios = augment_audio(y, sr)

    mfccs_list = []
    for audio in augmented_audios:
        mfccs = librosa.feature.mfcc(y=audio, sr=sr, n_mfcc=n_mfcc)
        mfccs = mfccs.T  # Transpose to shape (time_steps, n_mfcc)
        mfccs = pad_sequences([mfccs], maxlen=max_length, dtype='float32', padding='post', truncating='post')[0]
        mfccs_list.append(mfccs)
    return mfccs_list

# Process Dataset with Augmentation
def process_dataset(audio_folder, csv_file, max_length=200):
    df = pd.read_csv(csv_file)
    X, y = [], []

    for _, row in tqdm(df.iterrows(), total=df.shape[0], desc="Processing dataset"):  # Track progress with tqdm
        patient_id = str(row['Patient ID'])
        murmur = row['Murmur']

        patient_folder = os.path.join(audio_folder, patient_id)
        if os.path.exists(patient_folder):
            for file in os.listdir(patient_folder):
                if file.endswith(('.wav', '.mp3')):
                    file_path = os.path.join(patient_folder, file)
                    augmented_mfccs = load_and_preprocess_audio(file_path, max_length=max_length)
                    X.extend(augmented_mfccs)  # Append all augmentations
                    y.extend([murmur] * len(augmented_mfccs))  # Same label for all augmentations

    return np.array(X), y

# Paths
audio_folder = "AI models/Severity Model/Organized_Patients_final"
csv_file = "AI models/Severity Model/Severity_training_data.csv"

# Load dataset with augmentation
X, y = process_dataset(audio_folder, csv_file)
X = np.expand_dims(X, axis=-1)  # Add channel dimension

# Encode labels
unique_labels = list(set(y))
label_to_index = {label: idx for idx, label in enumerate(unique_labels)}
y_encoded = np.array([label_to_index[label] for label in y])
y_categorical = to_categorical(y_encoded, num_classes=len(unique_labels))

# Train-test split
X_train, X_test, y_train, y_test = train_test_split(X, y_categorical, test_size=0.2, random_state=42)

# Flatten for Machine Learning models
X_train_flat = X_train.reshape(X_train.shape[0], -1)
X_test_flat = X_test.reshape(X_test.shape[0], -1)

# Build and Train CNN Model
def build_cnn_model(input_shape, num_classes):
    model = Sequential([
        Conv2D(32, (3, 3), activation='relu', input_shape=input_shape),
        MaxPooling2D((2, 2)),
        Conv2D(64, (3, 3), activation='relu'),
        MaxPooling2D((2, 2)),
        Flatten(),
        Dense(128, activation='relu'),
        Dropout(0.5),
        Dense(num_classes, activation='softmax')
    ])
    model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
    return model

input_shape = X_train.shape[1:]
cnn_model = build_cnn_model(input_shape, len(unique_labels))

# Use tqdm for batch processing during training
epochs = 10
batch_size = 32
cnn_history = []
for epoch in tqdm(range(epochs), desc="Training CNN Model"):
    cnn_model.fit(X_train, y_train, batch_size=batch_size, epochs=1, validation_data=(X_test, y_test), verbose=0)

test_loss, test_accuracy = cnn_model.evaluate(X_test, y_test)
print(f"CNN Test Accuracy: {test_accuracy * 100:.2f}%")

# Train LSTM Model with Progress Bar
def build_lstm_model(input_shape, num_classes):
    model = Sequential([
        LSTM(64, input_shape=input_shape, return_sequences=False),
        Dense(128, activation='relu'),
        Dropout(0.5),
        Dense(num_classes, activation='softmax')
    ])
    model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
    return model

X_train_lstm = X_train.reshape(X_train.shape[0], X_train.shape[1], -1)
X_test_lstm = X_test.reshape(X_test.shape[0], X_test.shape[1], -1)
lstm_model = build_lstm_model(X_train_lstm.shape[1:], len(unique_labels))

for epoch in tqdm(range(epochs), desc="Training LSTM Model"):
    lstm_model.fit(X_train_lstm, y_train, batch_size=batch_size, epochs=1, validation_data=(X_test_lstm, y_test), verbose=0)

test_loss_lstm, test_accuracy_lstm = lstm_model.evaluate(X_test_lstm, y_test)
print(f"LSTM Test Accuracy: {test_accuracy_lstm * 100:.2f}%")

# Random Forest Model
rf_model = RandomForestClassifier(n_estimators=100, random_state=42)
rf_model.fit(X_train_flat, np.argmax(y_train, axis=1))
rf_predictions = rf_model.predict(X_test_flat)
rf_accuracy = accuracy_score(np.argmax(y_test, axis=1), rf_predictions)
print(f"Random Forest Accuracy: {rf_accuracy * 100:.2f}%")

# XGBoost Model
xgb_model = XGBClassifier(use_label_encoder=False, eval_metric='mlogloss')
xgb_model.fit(X_train_flat, np.argmax(y_train, axis=1))
xgb_predictions = xgb_model.predict(X_test_flat)
xgb_accuracy = accuracy_score(np.argmax(y_test, axis=1), xgb_predictions)
print(f"XGBoost Accuracy: {xgb_accuracy * 100:.2f}%")

