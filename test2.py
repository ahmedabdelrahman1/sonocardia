import serial
import wave
import numpy as np

# 🎤 Setup Serial Connection
ser = serial.Serial('COM9', 115200, timeout=1)  # Adjust to your ESP32 port

# 🎵 WAV File Setup
SAMPLE_RATE = 8000  # ✅ Match ESP32 sample rate
wav_file = wave.open("max9814_audio.wav", "w")
wav_file.setnchannels(1)  # Mono
wav_file.setsampwidth(2)  # 16-bit samples
wav_file.setframerate(SAMPLE_RATE)

audio_data = []

# 🔄 Moving Average Filter (Reduces Noise)
def moving_average_filter(data, window_size=5):
    return np.convolve(data, np.ones(window_size)/window_size, mode='valid')

try:
    print("🎤 Recording audio... Press Ctrl+C to stop.")
    
    while True:
        raw_data = ser.read(2)  # 📡 Read exactly 2 bytes (16-bit sample)
        
        if len(raw_data) == 2:
            sample = int.from_bytes(raw_data, byteorder='little', signed=True)
            audio_data.append(sample)

except KeyboardInterrupt:
    print("\n💾 Saving audio...")

    # 📉 Convert list to numpy array
    audio_array = np.array(audio_data, dtype=np.int16)

    # 🔄 Apply Moving Average Filter (Optional)
    audio_array = moving_average_filter(audio_array)

    # 🔊 Normalize Audio (Optional)
    if np.max(np.abs(audio_array)) > 0:
        audio_array = np.int16((audio_array / np.max(np.abs(audio_array))) * 32767)

    # 🎼 Save as WAV
    wav_file.writeframes(audio_array.tobytes())
    wav_file.close()

    print("✅ Audio saved as max9814_audio.wav! 🎶")
