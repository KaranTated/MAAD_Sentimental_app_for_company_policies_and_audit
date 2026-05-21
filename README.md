# The Sentinel: AI Compliance Auditor

Secure document verification powered by Groq Llama 3.2 Vision.

## Security Configuration

To run "The Sentinel", you must provide the necessary API keys and PINs at compile time using `--dart-define`.

### **Environment Variables**
- `GROQ_API_KEY`: Your Groq API key for Llama 3.2 Vision.
- `GEMINI_API_KEY`: Your Gemini API key for rule parsing (Admin Console).
- `ADMIN_PIN`: The access code for Admin Operations (Default suggestion: `1234`).
- `AUDITOR_PIN`: The access code for Auditor Interface (Default suggestion: `5678`).

## Running the App

Use the following command to launch the app securely:

```bash
flutter run \
  --dart-define=GROQ_API_KEY=your_groq_key \
  --dart-define=GEMINI_API_KEY=your_gemini_key \
  --dart-define=ADMIN_PIN=1234 \
  --dart-define=AUDITOR_PIN=5678
```

## Features
- **Multimodal Scanner**: Checks images and PDFs for compliance rules.
- **AI Rule Parser**: Admin can define rules in plain English.
- **Persistence**: Full scan history stored locally via Hive.
- **Analytics**: Visualization of compliance trends.
