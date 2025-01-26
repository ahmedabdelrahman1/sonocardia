# import os
# import librosa
# import librosa.display
# import numpy as np
# import pandas as pd
# import tensorflow as tf
# import matplotlib.pyplot as plt
# from tqdm import tqdm  # Added for progress bars
# from sklearn.model_selection import train_test_split
# from sklearn.ensemble import RandomForestClassifier
# from sklearn.metrics import accuracy_score
# from xgboost import XGBClassifier
# from tensorflow.keras.models import Sequential
# from tensorflow.keras.layers import Conv2D, MaxPooling2D, Flatten, Dense, Dropout, LSTM
# from tensorflow.keras.utils import to_categorical
# from tensorflow.keras.preprocessing.sequence import pad_sequences
#########################################################################################

import os
import numpy as np
import pandas as pd
import librosa
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.svm import SVC
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import Conv2D, MaxPooling2D, Flatten, Dense, Dropout, LSTM
from tensorflow.keras.utils import to_categorical
from tensorflow.keras.preprocessing.sequence import pad_sequences
from sklearn.preprocessing import LabelEncoder
from sklearn.metrics import classification_report
from tqdm import tqdm

# Audio Preprocessing
def preprocess_audio(file_path, sr=22050, n_mfcc=13, max_length=200):
    y, _ = librosa.load(file_path, sr=sr)
    y = librosa.util.normalize(y)
    mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=n_mfcc)
    mfccs = pad_sequences([mfccs.T], maxlen=max_length, dtype='float32', padding='post', truncating='post')[0]
    return mfccs

# Data Loading and Augmentation
def load_dataset(audio_folder, csv_file, augment=True):
    df = pd.read_csv(csv_file)
    X, y = [], []

    for _, row in tqdm(df.iterrows(), total=df.shape[0], desc="Processing dataset"):
        patient_id = str(row['Patient ID'])
        murmur = row['Murmur']
        patient_folder = os.path.join(audio_folder, patient_id)

        if os.path.exists(patient_folder):
            for file in os.listdir(patient_folder):
                if file.endswith(('.wav', '.mp3')):
                    file_path = os.path.join(patient_folder, file)
                    mfccs = preprocess_audio(file_path)
                    X.append(mfccs)
                    y.append(murmur)

                    if augment:
                        for _ in range(2):
                            augmented_mfccs = preprocess_audio(file_path, sr=np.random.randint(20000, 24000))
                            X.append(augmented_mfccs)
                            y.append(murmur)

    return np.array(X), np.array(y)

# Train-Test Split
def split_data(X, y, test_size=0.2, random_state=42):
    le = LabelEncoder()
    y_encoded = le.fit_transform(y)
    y_categorical = to_categorical(y_encoded)

    X_train, X_test, y_train, y_test = train_test_split(X, y_categorical, test_size=test_size, random_state=random_state, stratify=y_categorical)
    return X_train, X_test, y_train, y_test, le

# Build Models
def train_cnn_model(X_train, y_train, X_test, y_test, epochs=10, batch_size=32):
    model = Sequential([
        Conv2D(32, (3, 3), activation='relu', input_shape=(X_train.shape[1], X_train.shape[2], 1)),
        MaxPooling2D((2, 2)),
        Conv2D(64, (3, 3), activation='relu'),
        MaxPooling2D((2, 2)),
        Flatten(),
        Dense(128, activation='relu'),
        Dropout(0.5),
        Dense(y_train.shape[1], activation='softmax')
    ])
    model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
    model.fit(np.expand_dims(X_train, axis=-1), y_train, validation_data=(np.expand_dims(X_test, axis=-1), y_test), epochs=epochs, batch_size=batch_size, verbose=0)
    return model

def train_lstm_model(X_train, y_train, X_test, y_test, epochs=10, batch_size=32):
    model = Sequential([
        LSTM(64, input_shape=(X_train.shape[1], X_train.shape[2]), return_sequences=False),
        Dense(128, activation='relu'),
        Dropout(0.5),
        Dense(y_train.shape[1], activation='softmax')
    ])
    model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
    model.fit(X_train, y_train, validation_data=(X_test, y_test), epochs=epochs, batch_size=batch_size, verbose=0)
    return model

def train_rf_model(X_train, y_train, X_test, y_test):
    X_train_flat = X_train.reshape(X_train.shape[0], -1)
    X_test_flat = X_test.reshape(X_test.shape[0], -1)
    model = RandomForestClassifier(n_estimators=100, random_state=42)
    model.fit(X_train_flat, np.argmax(y_train, axis=1))
    return model

def train_svm_model(X_train, y_train, X_test, y_test):
    X_train_flat = X_train.reshape(X_train.shape[0], -1)
    X_test_flat = X_test.reshape(X_test.shape[0], -1)
    model = SVC(kernel='rbf', C=1, gamma='auto')
    model.fit(X_train_flat, np.argmax(y_train, axis=1))
    return model

# Main Function
def main():
    audio_folder = "AI models/Severity Model/Organized_Patients_final"
    csv_file = "AI models/Severity Model/Severity_training_data.csv"

    X, y = load_dataset(audio_folder, csv_file)
    X_train, X_test, y_train, y_test, le = split_data(X, y)

    cnn_model = train_cnn_model(X_train, y_train, X_test, y_test)
    lstm_model = train_lstm_model(X_train, y_train, X_test, y_test)
    rf_model = train_rf_model(X_train, y_train, X_test, y_test)
    svm_model = train_svm_model(X_train, y_train, X_test, y_test)

    print(f"CNN Accuracy: {cnn_model.evaluate(np.expand_dims(X_test, axis=-1), y_test)[1] * 100:.2f}%")
    print(f"LSTM Accuracy: {lstm_model.evaluate(X_test, y_test)[1] * 100:.2f}%")
    print(f"Random Forest Accuracy: {rf_model.score(X_test.reshape(X_test.shape[0], -1), np.argmax(y_test, axis=1)) * 100:.2f}%")
    print(f"SVM Accuracy: {svm_model.score(X_test.reshape(X_test.shape[0], -1), np.argmax(y_test, axis=1)) * 100:.2f}%")

    y_pred = cnn_model.predict(np.expand_dims(X_test, axis=-1))
    print("\nClassification Report:")
    print(classification_report(np.argmax(y_test, axis=1), np.argmax(y_pred, axis=1), target_names=le.classes_))

if __name__ == "__main__":
    main()