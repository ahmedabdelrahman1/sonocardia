import os
import numpy as np
import librosa
import librosa.display
import tensorflow as tf
import tensorflow_hub as hub
from tensorflow.keras.layers import Input, Dense, Dropout, BatchNormalization
from tensorflow.keras.models import Model
from sklearn.preprocessing import StandardScaler
from sklearn.model_selection import train_test_split
from sklearn.metrics import accuracy_score
from sklearn.ensemble import RandomForestClassifier
import xgboost as xgb
import pandas as pd
from tqdm import tqdm
import warnings
import random
import joblib  # Added for scaler persistence
warnings.filterwarnings('ignore')

class UnifiedClassifier:
    def __init__(self, num_classes):
        self.scaler = StandardScaler()
        self.xgb_model = xgb.XGBClassifier(
            n_estimators=200,
            max_depth=6,
            learning_rate=0.1,
            random_state=42,
            n_jobs=-1
        )
        
        # Create YAMNet model
        self.num_classes = num_classes
        self.create_yamnet_model()
        print("Models initialized successfully")

    def create_yamnet_model(self):
        try:
            # Load YAMNet model
            yamnet_model = hub.load('https://tfhub.dev/google/yamnet/1')
            
            class YAMNetModel(tf.keras.Model):
                def __init__(self, num_classes):
                    super(YAMNetModel, self).__init__()
                    self.yamnet = yamnet_model
                    self.dense1 = Dense(512, activation='relu')
                    self.bn1 = BatchNormalization()
                    self.dropout1 = Dropout(0.5)
                    self.dense2 = Dense(256, activation='relu')
                    self.bn2 = BatchNormalization()
                    self.dropout2 = Dropout(0.3)
                    self.output_layer = Dense(num_classes, activation='softmax')

                def call(self, inputs, training=False):
                    # Process batch using TensorFlow operations
                    def process_waveform(waveform):
                        scores, embeddings, _ = self.yamnet(waveform)
                        return tf.reduce_mean(embeddings, axis=0)

                    # Use map_fn to process each waveform in the batch
                    all_embeddings = tf.map_fn(
                        process_waveform,
                        inputs,
                        fn_output_signature=tf.TensorSpec(shape=(1024,), dtype=tf.float32)
                    )

                    # Pass through dense layers
                    x = self.dense1(all_embeddings)
                    x = self.bn1(x, training=training)
                    x = self.dropout1(x, training=training)
                    x = self.dense2(x)
                    x = self.bn2(x, training=training)
                    x = self.dropout2(x, training=training)
                    return self.output_layer(x)

            # Create and compile the model with the updated number of classes
            self.yamnet_model = YAMNetModel(num_classes=self.num_classes)
            
            # Create a dummy input to build the model
            dummy_input = tf.zeros([48000], dtype=tf.float32)  # 1D tensor
            _ = self.yamnet_model(tf.expand_dims(dummy_input, axis=0))  # Add batch dimension
            
            self.yamnet_model.compile(
                optimizer=tf.keras.optimizers.Adam(learning_rate=0.0001),
                loss='sparse_categorical_crossentropy',
                metrics=['accuracy']
            )
            
            print("YAMNet model created successfully")
            
        except Exception as e:
            print(f"Error creating YAMNet model: {e}")
            raise

    def preprocess_audio(self, file_path):
        try:
            signal, sr = librosa.load(file_path, sr=22050, duration=10.0)
            if len(signal) < sr * 10:
                signal = np.pad(signal, (0, sr * 10 - len(signal)))
            return signal, sr
        except Exception as e:
            print(f"Error loading {file_path}: {e}")
            return None, None

    def preprocess_audio_for_yamnet(self, file_path):
        try:
            # Load audio file at 16kHz
            signal, sr = librosa.load(file_path, sr=16000)
            
            # Pad or truncate to 3 seconds (48000 samples)
            if len(signal) < 48000:
                signal = np.pad(signal, (0, 48000 - len(signal)))
            else:
                signal = signal[:48000]
            
            # Normalize
            signal = signal / np.abs(signal).max()
            
            # Convert to float32
            signal = signal.astype(np.float32)
            
            return signal
                
        except Exception as e:
            print(f"Error preprocessing for YAMNet {file_path}: {e}")
            return None

    def extract_features(self, signal, sr):
        try:
            # Enhanced feature extraction
            mfccs = librosa.feature.mfcc(y=signal, sr=sr, n_mfcc=13)
            spectral_centroids = librosa.feature.spectral_centroid(y=signal, sr=sr)[0]
            spectral_rolloff = librosa.feature.spectral_rolloff(y=signal, sr=sr)[0]
            zcr = librosa.feature.zero_crossing_rate(signal)[0]
            
            # Combine all features
            features = np.concatenate([
                np.mean(mfccs.T, axis=0),
                [np.mean(spectral_centroids)],
                [np.mean(spectral_rolloff)],
                [np.mean(zcr)]
            ])
            return features
        except Exception as e:
            print(f"Feature extraction error: {e}")
            return None

    def prepare_data(self, data_dir, labels, max_samples_per_class=130):
        processed_features = []
        yamnet_features = []
        valid_labels = []
        
        print("\nScanning directories...")
        # Only count files in the labels we're going to use
        total_files = sum([len([f for f in os.listdir(os.path.join(data_dir, label)) 
                            if f.endswith(('.wav', '.mp3'))]) 
                        for label in labels if os.path.exists(os.path.join(data_dir, label))])
        print(f"Total files found across all selected classes: {total_files}")

        for label_idx, label in enumerate(labels):
            label_dir = os.path.join(data_dir, label)
            if not os.path.exists(label_dir):
                print(f"Directory not found: {label_dir}")
                continue

            print(f"\nProcessing {label} files...")
            files = [f for f in os.listdir(label_dir) if f.endswith(('.wav', '.mp3'))]
            
            # Limit to max_samples_per_class files per class
            if len(files) > max_samples_per_class:
                print(f"Limiting {label} class to {max_samples_per_class} files")
                files = random.sample(files, max_samples_per_class)
            
            for file in tqdm(files, desc=f"Processing {label}"):
                try:
                    file_path = os.path.join(label_dir, file)
                    
                    # Process for YAMNet
                    yamnet_input = self.preprocess_audio_for_yamnet(file_path)
                    
                    # Process for XGBoost
                    signal, sr = self.preprocess_audio(file_path)
                    if signal is not None and sr is not None:
                        features = self.extract_features(signal, sr)
                        
                        if features is not None and yamnet_input is not None:
                            processed_features.append(features)
                            yamnet_features.append(yamnet_input)
                            valid_labels.append(label_idx)  # Use the index in the labels list
                            
                except Exception as e:
                    print(f"Error processing {file}: {e}")
                    continue

        print("\nProcessing completed!")
        print(f"Successfully processed {len(processed_features)} files")

        if len(processed_features) == 0:
            raise ValueError("No files were successfully processed!")

        # Convert to numpy arrays
        X = np.array(processed_features)
        X = self.scaler.fit_transform(X)
        yamnet_features = np.array(yamnet_features)
        y = np.array(valid_labels)
        
        # Save the scaler for later use in inference
        scaler_path = 'feature_scaler.joblib'
        joblib.dump(self.scaler, scaler_path)
        print(f"Feature scaler saved to {scaler_path}")

        return X, yamnet_features, y

    def train(self, X_train, yamnet_features_train, y_train):
        callbacks = [
            tf.keras.callbacks.EarlyStopping(
                monitor='val_accuracy',
                patience=10,
                restore_best_weights=True
            ),
            tf.keras.callbacks.ReduceLROnPlateau(
                monitor='val_loss',
                factor=0.2,
                patience=5,
                min_lr=1e-6
            ),
            tf.keras.callbacks.ModelCheckpoint(
                'best_yamnet_model.h5',
                monitor='val_accuracy',
                save_best_only=True
            )
        ]

        print(f"YAMNet features shape: {yamnet_features_train.shape}")
        print(f"Labels shape: {y_train.shape}")

        # Train YAMNet
        print("\nTraining YAMNet model...")
        try:
            # Calculate the number of samples for validation
            n_samples = len(yamnet_features_train)
            val_split = 0.2
            n_val = int(n_samples * val_split)
            
            # Create random permutation of indices
            indices = np.random.permutation(n_samples)
            
            # Split indices for training and validation
            train_idx = indices[n_val:]
            val_idx = indices[:n_val]
            
            # Split the data using the indices
            X_train_yamnet = yamnet_features_train[train_idx]
            y_train_yamnet = y_train[train_idx]
            X_val_yamnet = yamnet_features_train[val_idx]
            y_val_yamnet = y_train[val_idx]
            
            # Create training dataset with smaller batch size
            train_dataset = tf.data.Dataset.from_tensor_slices(
                (X_train_yamnet, y_train_yamnet)
            ).shuffle(buffer_size=1000).batch(16)

            # Create validation dataset
            val_dataset = tf.data.Dataset.from_tensor_slices(
                (X_val_yamnet, y_val_yamnet)
            ).batch(16)

            history = self.yamnet_model.fit(
                train_dataset,
                validation_data=val_dataset,
                epochs=20,
                callbacks=callbacks,
                verbose=1
            )
            
            print("\nYAMNet training completed successfully")

        except Exception as e:
            print(f"Error during YAMNet training: {e}")
            raise

        # Train XGBoost
        print("\nTraining XGBoost model...")
        self.xgb_model.fit(X_train, y_train)

        # Save XGBoost model
        xgb_model_path = 'best_xgb_model.json'
        self.xgb_model.save_model(xgb_model_path)
        print(f"XGBoost model saved to {xgb_model_path}")

        return history

    def evaluate(self, X_test, yamnet_features_test, y_test, labels):
        try:
            # Import necessary metrics
            from sklearn.metrics import accuracy_score, f1_score, mean_squared_error, confusion_matrix
            import matplotlib.pyplot as plt
            import seaborn as sns
            
            # Create test dataset
            test_dataset = tf.data.Dataset.from_tensor_slices(
                (yamnet_features_test, y_test)
            ).batch(16)
            
            # Get predictions from YAMNet
            yamnet_probs = self.yamnet_model.predict(test_dataset)
            
            # Get predictions from XGBoost
            xgb_probs = self.xgb_model.predict_proba(X_test)
            
            # Modified ensemble weights to favor XGBoost since it outperforms YAMNet
            ensemble_weights = {
                'yamnet': 0.3,  # Reduced from 0.7
                'xgb': 0.7      # Increased from 0.3
            }
            
            # Combine predictions with weights
            ensemble_probs = (
                ensemble_weights['yamnet'] * yamnet_probs +
                ensemble_weights['xgb'] * xgb_probs
            )
            
            # Get final predictions
            yamnet_preds = np.argmax(yamnet_probs, axis=1)
            xgb_preds = np.argmax(xgb_probs, axis=1)
            ensemble_preds = np.argmax(ensemble_probs, axis=1)
            
            # Calculate accuracies
            yamnet_acc = accuracy_score(y_test, yamnet_preds)
            xgb_acc = accuracy_score(y_test, xgb_preds)
            ensemble_acc = accuracy_score(y_test, ensemble_preds)
            
            # Calculate F1 scores (macro average)
            yamnet_f1 = f1_score(y_test, yamnet_preds, average='macro')
            xgb_f1 = f1_score(y_test, xgb_preds, average='macro')
            ensemble_f1 = f1_score(y_test, ensemble_preds, average='macro')
            
            # Calculate MSE (need to convert to one-hot for this)
            from sklearn.preprocessing import OneHotEncoder
            encoder = OneHotEncoder(sparse_output=False)
            y_test_onehot = encoder.fit_transform(y_test.reshape(-1, 1))
            
            yamnet_mse = mean_squared_error(y_test_onehot, yamnet_probs)
            xgb_mse = mean_squared_error(y_test_onehot, xgb_probs)
            ensemble_mse = mean_squared_error(y_test_onehot, ensemble_probs)
            
            # Generate confusion matrices
            yamnet_cm = confusion_matrix(y_test, yamnet_preds)
            xgb_cm = confusion_matrix(y_test, xgb_preds)
            ensemble_cm = confusion_matrix(y_test, ensemble_preds)
            
            # Print metrics
            print(f"\nModel Accuracies:")
            print(f"YAMNet Accuracy: {yamnet_acc:.4f}")
            print(f"XGBoost Accuracy: {xgb_acc:.4f}")
            print(f"Ensemble Accuracy: {ensemble_acc:.4f}")
            
            print(f"\nF1 Scores (macro):")
            print(f"YAMNet F1: {yamnet_f1:.4f}")
            print(f"XGBoost F1: {xgb_f1:.4f}")
            print(f"Ensemble F1: {ensemble_f1:.4f}")
            
            print(f"\nMean Squared Errors:")
            print(f"YAMNet MSE: {yamnet_mse:.4f}")
            print(f"XGBoost MSE: {xgb_mse:.4f}")
            print(f"Ensemble MSE: {ensemble_mse:.4f}")
            
            # Plot confusion matrices - use updated labels list
            plt.figure(figsize=(20, 15))
            
            plt.subplot(1, 3, 1)
            sns.heatmap(yamnet_cm, annot=True, fmt='d', cmap='Blues', 
                        xticklabels=labels, yticklabels=labels)
            plt.title('YAMNet Confusion Matrix')
            plt.xlabel('Predicted')
            plt.ylabel('True')
            
            plt.subplot(1, 3, 2)
            sns.heatmap(xgb_cm, annot=True, fmt='d', cmap='Blues', 
                        xticklabels=labels, yticklabels=labels)
            plt.title('XGBoost Confusion Matrix')
            plt.xlabel('Predicted')
            plt.ylabel('True')
            
            plt.subplot(1, 3, 3)
            sns.heatmap(ensemble_cm, annot=True, fmt='d', cmap='Blues', 
                        xticklabels=labels, yticklabels=labels)
            plt.title('Ensemble Confusion Matrix')
            plt.xlabel('Predicted')
            plt.ylabel('True')
            
            plt.tight_layout()
            plt.savefig('confusion_matrices.png')
            print("\nConfusion matrices saved to 'confusion_matrices.png'")
            
            # Explanation of metrics
            print("\n--- EXPLANATION OF METRICS ---")
            print("\n1. Accuracy Score:")
            print("   - What it is: The ratio of correctly predicted instances to the total instances.")
            print("   - Interpretation: Higher is better (0-1 range). Shows overall correctness of predictions.")
            print("   - When to use: Good for balanced datasets but can be misleading with imbalanced data.")
            
            print("\n2. F1 Score:")
            print("   - What it is: The harmonic mean of precision and recall.")
            print("   - Interpretation: Higher is better (0-1 range). Balances precision and recall.")
            print("   - When to use: Especially useful for imbalanced datasets where accuracy can be misleading.")
            print("   - Macro average: Calculates metrics for each class independently and then takes the average.")
            
            print("\n3. Mean Squared Error (MSE):")
            print("   - What it is: Average of squared differences between predicted probabilities and actual values.")
            print("   - Interpretation: Lower is better. Measures the average squared difference between predicted probabilities and true one-hot encoded labels.")
            print("   - When to use: Useful when you want to penalize larger errors more heavily.")
            
            print("\n4. Confusion Matrix:")
            print("   - What it is: A table showing correct predictions and types of errors made by the classifier.")
            print("   - Interpretation: Diagonal elements show correct predictions; off-diagonal elements show misclassifications.")
            print("   - It helps identify which classes are being confused with each other.")
            
            return {
                'accuracy': {
                    'yamnet': yamnet_acc,
                    'xgboost': xgb_acc,
                    'ensemble': ensemble_acc
                },
                'f1_score': {
                    'yamnet': yamnet_f1,
                    'xgboost': xgb_f1,
                    'ensemble': ensemble_f1
                },
                'mse': {
                    'yamnet': yamnet_mse,
                    'xgboost': xgb_mse,
                    'ensemble': ensemble_mse
                }
            }
                
        except Exception as e:
            print(f"Error during evaluation: {e}")
            import traceback
            print(traceback.format_exc())
            raise

def main():
    try:
        print("Starting the program...")
        # Update this path to your dataset location
        data_dir = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\(ORIGINAL)DATASET-HEARTSOUNDS"
        
        # Updated labels to exclude 'extrahls', 'extrastole', and 'special cases'
        labels = ['abnormal', 'artifact', 'murmur', 'normal']
        
        # Verify data directory exists
        if not os.path.exists(data_dir):
            raise FileNotFoundError(f"Data directory not found: {data_dir}")

        print("\nInitializing classifier...")
        # Pass the number of classes to the constructor
        classifier = UnifiedClassifier(num_classes=len(labels))
        
        print("\nPreparing data...")
        # Pass the max_samples_per_class parameter to limit each class to 130 files
        X, yamnet_features, y = classifier.prepare_data(data_dir, labels, max_samples_per_class=200)
        
        print("\nSplitting data...")
        X_train, X_test, yamnet_features_train, yamnet_features_test, y_train, y_test = train_test_split(
            X, yamnet_features, y, test_size=0.2, random_state=42, stratify=y
        )

        print("\nTraining models...")
        classifier.train(X_train, yamnet_features_train, y_train)

        print("\nEvaluating models...")
        # Pass the labels list to the evaluate method
        classifier.evaluate(X_test, yamnet_features_test, y_test, labels)

    except Exception as e:
        print(f"\nAn error occurred: {str(e)}")
        import traceback
        print(traceback.format_exc())
if __name__ == "__main__":
    main()