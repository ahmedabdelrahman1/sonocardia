from flask import Flask, request, jsonify
from flask_cors import CORS
import librosa
import numpy as np
import io
import soundfile as sf
from xgboost import XGBClassifier
import os
from tqdm import tqdm
from sklearn.preprocessing import StandardScaler
import joblib
import logging

logging.basicConfig(
    level=logging.DEBUG,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler("flask_app.log"),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

app = Flask(__name__)
CORS(app)  # Enable CORS for all routes

# Load the trained XGBoost model
MODEL_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\models\best_xgb_model.json"
SCALER_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\models\feature_scaler.joblib"
try:
    model = XGBClassifier()
    model.load_model(MODEL_PATH)
    logger.info(f"XGBoost model loaded successfully from {MODEL_PATH}")
except Exception as e:
    logger.error(f"Failed to load XGBoost model: {e}")
    raise

# Load the fitted scaler
try:
    scaler = joblib.load(SCALER_PATH)
    logger.info(f"Feature scaler loaded successfully from {SCALER_PATH}")
except Exception as e:
    logger.error(f"Failed to load feature scaler: {e}")
    # If scaler cannot be loaded, initialize a new one as fallback
    # (not ideal, but better than crashing)
    logger.warning("Using new unfitted scaler as fallback")
    scaler = StandardScaler()

CLASS_LABELS = ["abnormal", "artifact", "murmur", "normal"]
logger.info(f"Class labels: {CLASS_LABELS}")


def preprocess_audio_file(file_path, sr=22050, duration=10.0):
    """
    Load and preprocess audio from a file path.
    Returns the audio signal and sample rate.
    """
    try:
        logger.debug(f"Loading audio file: {file_path}")
        signal, sr = librosa.load(file_path, sr=sr, duration=duration)
        
        # Convert to mono if stereo
        if len(signal.shape) > 1:
            signal = np.mean(signal, axis=1)
            logger.debug("Converted stereo to mono")
        
        # Ensure consistent length
        if len(signal) < sr * duration:
            logger.debug(f"Padding audio from {len(signal)} to {sr * duration} samples")
            signal = np.pad(signal, (0, int(sr * duration) - len(signal)))
        elif len(signal) > sr * duration:
            logger.debug(f"Truncating audio from {len(signal)} to {sr * duration} samples")
            signal = signal[:int(sr * duration)]
            
        logger.debug(f"Audio preprocessed successfully: {len(signal)} samples at {sr}Hz")
        return signal, sr
    except Exception as e:
        logger.error(f"Error loading {file_path}: {e}")
        return None, None

def extract_features(signal, sr):
    """
    Extract audio features for model prediction.
    """
    try:
        logger.debug("Extracting audio features...")
        
        # Extract features exactly as in the training code
        mfccs = librosa.feature.mfcc(y=signal, sr=sr, n_mfcc=13)
        spectral_centroids = librosa.feature.spectral_centroid(y=signal, sr=sr)[0]
        spectral_rolloff = librosa.feature.spectral_rolloff(y=signal, sr=sr)[0]
        zcr = librosa.feature.zero_crossing_rate(signal)[0]
        
        # Combine all features in the same order as training
        features = np.concatenate([
            np.mean(mfccs.T, axis=0),
            [np.mean(spectral_centroids)],
            [np.mean(spectral_rolloff)],
            [np.mean(zcr)]
        ])
        
        logger.debug(f"Features extracted successfully: {len(features)} features")
        logger.debug(f"Feature stats - min: {features.min()}, max: {features.max()}, mean: {features.mean()}")
        
        return features
    except Exception as e:
        logger.error(f"Error extracting features: {e}")
        return None

def preprocess_audio(audio_bytes, sr=22050, duration=10.0):
    """
    Process audio bytes using the identical approach as training.
    """
    try:
        logger.debug("Preprocessing audio from bytes...")
        
        # Convert bytes to numpy array
        audio_array, sample_rate = sf.read(io.BytesIO(audio_bytes))
        logger.debug(f"Audio loaded: {audio_array.shape}, {sample_rate}Hz")
        
        # Convert to mono if stereo
        if len(audio_array.shape) > 1:
            audio_array = np.mean(audio_array, axis=1)
            logger.debug("Converted stereo to mono")
        
        # Resample if needed
        if sample_rate != sr:
            logger.debug(f"Resampling from {sample_rate}Hz to {sr}Hz")
            audio_array = librosa.resample(
                y=audio_array, 
                orig_sr=sample_rate, 
                target_sr=sr
            )
        
        # Apply duration limit
        if len(audio_array) > sr * duration:
            logger.debug(f"Truncating audio from {len(audio_array)} to {int(sr * duration)} samples")
            audio_array = audio_array[:int(sr * duration)]
        
        # Pad if needed - CRITICAL STEP from training
        if len(audio_array) < sr * duration:
            logger.debug(f"Padding audio from {len(audio_array)} to {int(sr * duration)} samples")
            audio_array = np.pad(audio_array, (0, int(sr * duration) - len(audio_array)))
        
        # Extract features
        features = extract_features(audio_array, sr)
        
        # Ensure features are correctly shaped
        features_reshaped = features.reshape(1, -1)
        
        # Scale features using the loaded scaler
        features_scaled = scaler.transform(features_reshaped)
        logger.debug(f"Scaled features - shape: {features_scaled.shape}")
        logger.debug(f"Scaled feature stats - min: {features_scaled.min()}, max: {features_scaled.max()}, mean: {features_scaled.mean()}")
        
        return features_scaled
    except Exception as e:
        logger.error(f"Error in preprocessing: {e}")
        raise

def prepare_data(data_dir, labels):
    """
    Process audio files from directories and prepare feature vectors.
    
    Args:
        data_dir: Base directory containing subdirectories for each label
        labels: List of label names (subdirectory names)
    
    Returns:
        X: Feature matrix
        y: Labels
    """
    processed_features = []
    valid_labels = []
    
    logger.info("\nScanning directories...")
    total_files = sum([len([f for f in os.listdir(os.path.join(data_dir, label)) 
                        if f.endswith(('.wav', '.mp3'))]) 
                    for label in labels if os.path.exists(os.path.join(data_dir, label))])
    logger.info(f"Total files found: {total_files}")

    for label in labels:
        label_dir = os.path.join(data_dir, label)
        if not os.path.exists(label_dir):
            logger.warning(f"Directory not found: {label_dir}")
            continue

        logger.info(f"\nProcessing {label} files...")
        files = [f for f in os.listdir(label_dir) if f.endswith(('.wav', '.mp3'))]
        
        for file in tqdm(files, desc=f"Processing {label}"):
            try:
                file_path = os.path.join(label_dir, file)
                
                # Process for XGBoost
                signal, sr = preprocess_audio_file(file_path)
                if signal is not None and sr is not None:
                    features = extract_features(signal, sr)
                    
                    if features is not None:
                        processed_features.append(features)
                        valid_labels.append(labels.index(label))
                        
            except Exception as e:
                logger.error(f"Error processing {file}: {e}")
                continue

    logger.info("\nProcessing completed!")
    logger.info(f"Successfully processed {len(processed_features)} files")

    if len(processed_features) == 0:
        raise ValueError("No files were successfully processed!")

    # Convert to numpy arrays
    X = np.array(processed_features)
    X = scaler.transform(X)  # Use the loaded scaler
    y = np.array(valid_labels)

    return X, y


@app.route('/classify', methods=['POST'])
def classify_heart_sound():
    try:
        if 'audio' not in request.files:
            return jsonify({'status': 'error', 'error': 'No audio file provided'}), 400

        audio_file = request.files['audio']
        if audio_file.filename == '':
            return jsonify({'status': 'error', 'error': 'No selected file'}), 400

        # Read and preprocess using the updated function
        audio_bytes = audio_file.read()
        features = preprocess_audio(audio_bytes)
        
        # Print feature details for debugging
        print(f"Feature shape: {features.shape}")
        print(f"Feature values after scaling: {features.flatten()}")
        
        # Get prediction
        proba = model.predict_proba(features)[0]
        print(f"Raw probabilities: {proba}")
        
        predicted_index = int(np.argmax(proba))
        predicted_label = CLASS_LABELS[predicted_index]
        confidence = float(proba[predicted_index])
        
        print(f"Predicted index: {predicted_index}, Label: {predicted_label}")

        return jsonify({
            'status': 'success',
            'prediction': {
                'class_index': predicted_index,
                'class_label': predicted_label,
                'confidence': confidence,
                'all_probabilities': proba.tolist()
            },
            'audio_info': {
                'filename': audio_file.filename,
                'content_type': audio_file.content_type
            }
        })

    except Exception as e:
        print(f"Error in classification: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({'status': 'error', 'error': str(e)}), 500

@app.route('/debug', methods=['POST'])
def debug_features():
    """
    Debug endpoint to verify feature extraction process
    """
    try:
        if 'audio' not in request.files:
            return jsonify({'status': 'error', 'error': 'No audio file provided'}), 400

        audio_file = request.files['audio']
        audio_bytes = audio_file.read()
        
        # Get unscaled features
        signal, sr = sf.read(io.BytesIO(audio_bytes))
        if len(signal.shape) > 1:
            signal = np.mean(signal, axis=1)
            
        # Resample if needed
        if sr != 22050:
            signal = librosa.resample(y=signal, orig_sr=sr, target_sr=22050)
            sr = 22050
            
        unscaled_features = extract_features(signal, sr)
        
        # Scale features
        scaled_features = scaler.transform(unscaled_features.reshape(1, -1))
        
        # Get model prediction
        proba = model.predict_proba(scaled_features)[0]
        
        return jsonify({
            'status': 'success',
            'feature_stats': {
                'unscaled_features': unscaled_features.tolist(),
                'unscaled_min': float(np.min(unscaled_features)),
                'unscaled_max': float(np.max(unscaled_features)),
                'unscaled_mean': float(np.mean(unscaled_features)),
                'scaled_features': scaled_features.flatten().tolist(),
                'scaled_min': float(np.min(scaled_features)),
                'scaled_max': float(np.max(scaled_features)),
                'scaled_mean': float(np.mean(scaled_features)),
            },
            'prediction': {
                'probabilities': proba.tolist(),
                'predicted_class': int(np.argmax(proba)),
                'predicted_label': CLASS_LABELS[int(np.argmax(proba))],
            }
        })
    except Exception as e:
        logger.error(f"Debug error: {e}")
        return jsonify({'status': 'error', 'error': str(e)}), 500

@app.route('/batch_process', methods=['POST'])
def batch_process_route():
    """
    Endpoint to process a batch of files from a directory.
    Expects JSON with: 
    {
        "data_dir": "/path/to/data", 
        "labels": ["label1", "label2"]
    }
    """
    try:
        data = request.json
        if not data or 'data_dir' not in data or 'labels' not in data:
            return jsonify({'status': 'error', 'error': 'Missing required parameters'}), 400
            
        data_dir = data['data_dir']
        labels = data['labels']
        
        X, y = prepare_data(data_dir, labels)
        
        return jsonify({
            'status': 'success',
            'processed_files': len(y),
            'class_distribution': {label: int(np.sum(y == i)) for i, label in enumerate(labels)}
        })
        
    except Exception as e:
        print(f"Error in batch processing: {e}")
        return jsonify({'status': 'error', 'error': str(e)}), 500


@app.route('/health', methods=['GET'])
def health_check():
    """
    Simple health check endpoint.
    """
    return jsonify({
        'status': 'healthy',
        'model_loaded': model is not None
    })


@app.route('/model_info', methods=['GET'])
def model_info():
    """
    Debugging endpoint to show information about the model's features
    """
    feature_count = 16  # Based on your feature extraction code
    
    return jsonify({
        'status': 'success',
        'model_info': {
            'feature_count': feature_count,
            'feature_description': [
                '13 MFCC means',
                'Spectral centroid mean',
                'Spectral rolloff mean',
                'Zero crossing rate mean'
            ]
        }
    })


if __name__ == '__main__':
    app.run(debug=True, host='192.168.1.22', port=5000)