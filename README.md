# 🚀 Refulex - Fuel Delivery App

A complete fuel delivery application with Flutter frontend and Node.js backend.

## 📱 Features

### For Customers:
- 🔐 User authentication (Login/Register)
- 🗺️ Interactive map showing nearby fuel stations
- 📍 Real-time location tracking
- 🛒 Create fuel orders
- 📋 View order history and status
- 👤 User profile management

### For Pump Owners:
- 🔐 Owner authentication
- 📋 View and manage incoming orders
- ✅ Accept/Reject orders
- 📊 Track order status
- 👤 Owner profile management

## 🛠️ Setup Instructions

### Prerequisites
- Node.js (v14 or higher)
- MongoDB
- Flutter SDK
- Android Studio / Xcode
- Google Maps API Key

### Backend Setup

1. **Install dependencies:**
   ```bash
   cd backend
   npm install
   ```

2. **Start MongoDB:**
   ```bash
   # Make sure MongoDB is running on localhost:27017
   mongod
   ```

3. **Start the backend server:**
   ```bash
   npm start
   ```
   Server will run on `http://localhost:5001`

4. **Seed test data (optional):**
   ```bash
   curl -X POST http://localhost:5001/api/seed
   ```

### Frontend Setup

1. **Install dependencies:**
   ```bash
   cd frontend
   flutter pub get
   ```

2. **Configure Google Maps:**
   - Get a Google Maps API key from [Google Cloud Console](https://console.cloud.google.com/)
   - Replace `YOUR_GOOGLE_MAPS_API_KEY` in `android/app/src/main/AndroidManifest.xml`

3. **Run the app:**
   ```bash
   flutter run
   ```

## 🧪 Test Accounts

After seeding the database, you can use these test accounts:

- **Customer:** `customer@test.com` / `password123`
- **Pump Owner:** `owner@test.com` / `password123`

Or create new accounts through the registration screen.

## 📱 App Flow

### Customer Flow:
1. Login/Register
2. View map with nearby fuel stations
3. Tap on a station to see details
4. Create an order
5. Track order status
6. View order history

### Pump Owner Flow:
1. Login/Register as pump owner
2. View incoming orders
3. Accept/Reject orders
4. Update order status
5. Manage profile

## 🔧 API Endpoints

- `POST /api/auth/register` - User registration
- `POST /api/auth/login` - User login
- `GET /api/pumps/nearby` - Get nearby fuel stations
- `POST /api/orders` - Create new order
- `GET /api/orders/my` - Get user's orders
- `PUT /api/orders/:id` - Update order status

## 🚀 Quick Start

1. Clone the repository
2. Start MongoDB
3. Run backend: `cd backend && npm start`
4. Run frontend: `cd frontend && flutter run`
5. Use test accounts or create new ones

## 📝 Notes

- The app uses `10.0.2.2` for Android emulator to connect to localhost backend
- For physical devices, update the API URL in `lib/services/auth_service.dart`
- Make sure to add your Google Maps API key for map functionality
- The app includes location permissions for GPS functionality

## 🎯 Project Structure

```
Refulex_flutter/
├── backend/           # Node.js/Express backend
│   ├── server.js     # Main server file
│   └── package.json  # Backend dependencies
└── frontend/         # Flutter frontend
    ├── lib/
    │   ├── models/   # Data models
    │   ├── providers/ # State management
    │   ├── screens/  # UI screens
    │   └── services/ # API services
    └── pubspec.yaml  # Flutter dependencies
```

Enjoy your fuel delivery app! 🚗⛽
