from flask import Flask, request, jsonify
from flask_cors import CORS
import tensorflow as tf
import librosa
import numpy as np
from tensorflow.keras.preprocessing.sequence import pad_sequences
import os
import io
import soundfile as sf
import pandas as pd

app = Flask(__name__)
CORS(app)  # Enable CORS for all routes

# Load the trained model
model = tf.keras.models.load_model(r"C:\Users\admin\OneDrive\Desktop\GRAD_PROJECT\Grad_Pro\AI models\Severity Model\CNN_BESTMODEL.h5")

# Load the training data and create label mapping exactly as in training
csv_file = r"C:\Users\admin\OneDrive\Desktop\GRAD_PROJECT\Grad_Pro\AI models\Severity Model\Severity_training_data.csv"
df = pd.read_csv(csv_file)

# Create label mapping exactly as it was done during training
def create_label_mapping(df):
    # Extract the relevant columns in the same order as during training
    label_columns = ['Murmur', 'Murmur locations', 'Systolic murmur timing', 
                     'Most audible location', 'Diastolic murmur timing']
    
    # Create unique combinations of labels
    unique_combinations = df[label_columns].fillna('None').drop_duplicates()
    
    # Create the label mappings
    unique_labels = [tuple(row) for _, row in unique_combinations.iterrows()]
    label_to_index = {label: idx for idx, label in enumerate(unique_labels)}
    index_to_label = {idx: label for label, idx in label_to_index.items()}
    
    return label_to_index, index_to_label

# Create the mappings
LABEL_TO_INDEX, INDEX_TO_LABEL = create_label_mapping(df)

def preprocess_audio(audio_data, sr=22050, n_mfcc=13, max_length=200):
    try:
        # Convert bytes to numpy array
        audio_array, sample_rate = sf.read(io.BytesIO(audio_data))
        
        # Resample if necessary
        if sample_rate != sr:
            audio_array = librosa.resample(audio_array, orig_sr=sample_rate, target_sr=sr)
        
        # Normalize
        audio_array = librosa.util.normalize(audio_array)
        
        # Extract MFCC features
        mfccs = librosa.feature.mfcc(y=audio_array, sr=sr, n_mfcc=n_mfcc).T
        
        # Pad or truncate to ensure consistent shape
        mfccs = pad_sequences([mfccs], maxlen=max_length, dtype='float32', padding='post', truncating='post')[0]
        
        # Add dimensions for model input
        mfccs = np.expand_dims(mfccs, axis=-1)  # Add channel dimension
        mfccs = np.expand_dims(mfccs, axis=0)   # Add batch dimension
        
        return mfccs
    except Exception as e:
        print(f"Error in preprocessing: {str(e)}")
        raise

@app.route('/classify', methods=['POST'])
def classify_heart_sound():
    try:
        if 'audio' not in request.files:
            return jsonify({
                'status': 'error',
                'error': 'No audio file provided'
            }), 400
        
        audio_file = request.files['audio']
        if audio_file.filename == '':
            return jsonify({
                'status': 'error',
                'error': 'No selected file'
            }), 400
        
        # Read the audio file into memory
        audio_bytes = audio_file.read()
        
        # Preprocess the audio
        processed_audio = preprocess_audio(audio_bytes)
        
        # Make prediction
        predictions = model.predict(processed_audio)
        predicted_label_index = np.argmax(predictions)
        confidence = float(predictions[0][predicted_label_index])
        
        # Get the predicted label using the correct mapping
        predicted_label = INDEX_TO_LABEL.get(predicted_label_index)
        if predicted_label is None:
            raise ValueError(f"Invalid prediction index: {predicted_label_index}")
        
        # Return detailed prediction results
        return jsonify({
            'status': 'success',
            'prediction': {
                'label': predicted_label,
                'index': int(predicted_label_index),
                'confidence': confidence,
                'details': {
                    'murmur': predicted_label[0],
                    'murmur_locations': predicted_label[1],
                    'systolic_timing': predicted_label[2],
                    'most_audible_location': predicted_label[3],
                    'diastolic_timing': predicted_label[4]
                }
            },
            'audio_info': {
                'filename': audio_file.filename,
                'content_type': audio_file.content_type
            }
        })
        
    except Exception as e:
        print(f"Error in classification: {str(e)}")
        return jsonify({
            'status': 'error',
            'error': str(e)
        }), 500

@app.route('/health', methods=['GET'])
def health_check():
    return jsonify({
        'status': 'healthy',
        'model_loaded': model is not None,
        'num_classes': len(INDEX_TO_LABEL),
        'available_labels': {str(k): v for k, v in INDEX_TO_LABEL.items()}
    })

if __name__ == '__main__':
    app.run(debug=True, host='192.168.1.6', port=5000)

