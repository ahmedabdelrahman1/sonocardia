from flask import Flask, request, jsonify
import firebase_admin
from firebase_admin import credentials, firestore
import tensorflow as tf
import librosa
import numpy as np
from tensorflow.keras.preprocessing.sequence import pad_sequences
import os

app = Flask(__name__)

# Initialize Firebase
cred = credentials.Certificate(r"C:\Users\admin\OneDrive\Desktop\heart-dbc30-firebase-adminsdk-fbsvc-5b0b11f8aa.json")
firebase_admin.initialize_app(cred)
db = firestore.client()

# Load the trained model
model = tf.keras.models.load_model(r"C:\Users\admin\OneDrive\Desktop\GRAD_PROJECT\Grad_Pro\AI models\Severity Model\CNN_BESTMODEL.h5")

# Define label mapping
LABEL_MAPPING = {
    0: "Normal",
    1: "Murmur",
    2: "Extrasystole",
    3: "Artifact"
}

def preprocess_audio(audio_file, max_length=200, sr=22050, n_mfcc=13):
    # Load and preprocess the audio file
    y, sr = librosa.load(audio_file, sr=sr)
    y = librosa.util.normalize(y)
    mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=n_mfcc).T
    
    # Pad or truncate to ensure consistent shape
    mfccs = pad_sequences([mfccs], maxlen=max_length, dtype='float32', padding='post', truncating='post')[0]
    mfccs = np.expand_dims(mfccs, axis=-1)  # Add channel dimension
    mfccs = np.expand_dims(mfccs, axis=0)   # Add batch dimension
    
    return mfccs

# @app.route('/', methods=['GET','POST'])
# def home():
#     if request.method == 'POST':
#         data = request.get_json()
#         name = data['name']
#         age = data['age']
#         db.collection('users').add({'name':name, 'age':age})
#         return jsonify({'message':'User added successfully'})
#     else:
#         users = []
#         docs = db.collection('users').stream()
#         for docs in docs:
#             users.append(docs.to_dict())
#         return jsonify(users)

@app.route('/classify', methods=['POST'])
def classify_heart_sound():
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
    
    try:
        # Save the uploaded file temporarily
        temp_path = "temp_audio.wav"
        audio_file.save(temp_path)
        
        # Preprocess the audio
        processed_audio = preprocess_audio(temp_path)
        
        # Make prediction
        predictions = model.predict(processed_audio)
        predicted_label_index = np.argmax(predictions)
        confidence = float(predictions[0][predicted_label_index])
        
        # Get the predicted label
        predicted_label = LABEL_MAPPING.get(predicted_label_index, "Unknown")
        
        # Clean up temporary file
        os.remove(temp_path)
        
        # Return detailed prediction results
        return jsonify({
            'status': 'success',
            'prediction': {
                'label': predicted_label,
                'index': int(predicted_label_index),
                'confidence': confidence
            },
            'all_predictions': {
                label: float(predictions[0][idx])
                for idx, label in LABEL_MAPPING.items()
            }
        })
        
    except Exception as e:
        return jsonify({
            'status': 'error',
            'error': str(e)
        }), 500

if __name__ == '__main__':
    app.run(debug=True)

