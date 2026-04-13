# ⛽ Refulex — On-Demand Fuel Delivery Application

> A full-stack, cross-platform mobile application that connects customers with nearby fuel pump stations for doorstep fuel delivery — built with **Flutter** and **Node.js**.

---

## 📖 Project Overview

**Refulex** is an on-demand fuel delivery platform designed to eliminate the need for customers to travel to fuel stations. The app connects two types of users — **Customers** and **Pump Owners** — through a real-time, map-driven interface.

Customers can discover nearby fuel stations, place orders, and track delivery status, while pump owners manage their station listings, accept or reject incoming orders, and monitor revenue through a built-in analytics dashboard.

---

## 🚨 Problem Statement

Running out of fuel in inconvenient locations, long queues at petrol stations, and the absence of a reliable delivery mechanism create real friction for vehicle owners and businesses. Existing fuel retail infrastructure is entirely station-centric — customers must travel to the fuel rather than the fuel coming to them.

**Challenges in existing systems:**
- No standardised platform for on-demand fuel delivery
- No real-time visibility of nearby stations or their pricing
- Pump owners have no digital tooling to manage delivery orders or track business performance
- Lack of transparent cost estimation (fuel cost + delivery charge) before placing an order

---

## 💡 Solution Approach

Refulex addresses these gaps through a two-sided marketplace:

| Side | Role |
|---|---|
| **Customer** | Browses nearby pumps on a live map, places a fuel order, tracks its status |
| **Pump Owner** | Lists and manages pump stations, accepts/rejects orders, views analytics |

**Key design decisions:**
- **Role-based access control (RBAC)** — a single auth flow gates the correct dashboard (Customer vs. Pump Owner) based on the JWT claim.
- **Geospatial indexing** — MongoDB `2dsphere` index on pump locations enables fast `$near` proximity queries.
- **Stateless REST API** — every request carries a JWT; no server-side sessions required, enabling horizontal scalability.
- **Provider pattern (Flutter)** — lightweight state management via `provider` keeps UI reactive without over-engineering.
- **Transparent pricing** — order cost is computed server-side from live pump price × litres ordered + distance-based delivery charge, preventing client-side tampering.

---

## 🏗️ Architecture Overview

Refulex follows a **client-server monolith** architecture with a clear separation between the mobile frontend and the REST API backend.

```
┌──────────────────────────────────────────────────────────┐
│                  Flutter Mobile App                      │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐  │
│  │  Auth    │  │  Map /   │  │  Orders  │  │Analytics│  │
│  │  Screens │  │  Pumps   │  │  Screens │  │ Screen │  │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └───┬────┘  │
│       └─────────────┴─────────────┴─────────────┘        │
│                    AuthProvider (Provider)                │
│              HTTP (dart:http) + JWT Bearer Token         │
└─────────────────────────┬────────────────────────────────┘
                          │  REST API  (JSON over HTTP)
┌─────────────────────────▼────────────────────────────────┐
│              Node.js / Express Backend  :5001             │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐  │
│  │  /auth   │  │  /pumps  │  │  /orders │  │ /users │  │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └───┬────┘  │
│       └─────────────┴──────────────┴─────────────┘       │
│                JWT Middleware (auth guard)                │
└─────────────────────────┬────────────────────────────────┘
                          │  Mongoose ODM
┌─────────────────────────▼────────────────────────────────┐
│                  MongoDB  :27017                          │
│         Collections: users  |  pumps  |  orders          │
└──────────────────────────────────────────────────────────┘
```

**External integrations:**
- **Google Maps Flutter SDK** — interactive map rendering and marker placement
- **Geolocator** — device GPS access for current position
- **Geocoding** — reverse-geocoding coordinates to human-readable addresses

---

## 🔄 Technical Flow

### Customer placing an order

```
1. App launch
   └─> AuthProvider.checkAuthStatus()
       └─> GET /api/auth/verify  (JWT stored in SharedPreferences)
           ├─ Valid  → CustomerHomeScreen
           └─ Invalid → LoginScreen

2. Customer opens Map tab
   └─> Geolocator.getCurrentPosition()
       └─> GET /api/pumps/nearby?lat=&lng=&radius=25
           └─> MongoDB $near query on 2dsphere index
               └─> Returns list of Pump documents
                   └─> Rendered as GoogleMap markers

3. Customer taps a pump marker
   └─> OrderCreationScreen opens (pump details pre-filled)
       └─> Customer enters litres required
           └─> POST /api/orders
               Body: { pumpId, litres, customerLat, customerLng }
               └─> Server calculates:
                   fuelCost        = litres × pump.fuelPricePerLitre
                   deliveryCharge  = distanceKm × 2
                   totalAmount     = fuelCost + deliveryCharge
               └─> Order saved with status: "pending"
               └─> 201 response → Flutter shows confirmation

4. Customer tracks order
   └─> GET /api/orders/my
       └─> Orders listed with live status badges
```

### Pump owner managing orders

```
1. Login → role: "pump_owner" → OwnerHomeScreen

2. Orders tab
   └─> GET /api/orders/my
       └─> Server finds pumps owned by user, returns matching orders
           └─> Owner taps Accept / Reject
               └─> PUT /api/orders/:id  { status: "accepted" | "cancelled" }

3. Analytics tab
   └─> GET /api/orders/my  (all historical orders)
       └─> Client computes: totalRevenue, totalOrders,
           averageOrderValue, monthly breakdown
```

---

## 📂 Project Structure

```
Refulex_flutter/
│
├── backend/                        # Node.js / Express REST API
│   ├── server.js                   # Entry point: schemas, routes, auth middleware
│   ├── package.json                # Node dependencies
│   └── package-lock.json
│
└── frontend/                       # Flutter cross-platform app
    ├── pubspec.yaml                # Dart / Flutter dependencies
    ├── lib/
    │   ├── main.dart               # App entry point & AuthWrapper
    │   ├── theme/
    │   │   └── app_theme.dart      # Global Material theme
    │   ├── models/
    │   │   ├── user_model.dart     # User data class
    │   │   ├── pump_model.dart     # Pump data class (with GeoJSON parsing)
    │   │   └── order_model.dart    # Order data class
    │   ├── providers/
    │   │   └── auth_provider.dart  # Auth state (ChangeNotifier)
    │   ├── services/
    │   │   ├── auth_service.dart   # Auth API calls
    │   │   ├── delivery_service.dart # Delivery cost helpers
    │   │   └── location_service.dart # GPS / permission helpers
    │   └── screens/
    │       ├── auth/
    │       │   ├── login_screen.dart
    │       │   └── register_screen.dart
    │       ├── customer/
    │       │   ├── customer_home_screen.dart      # Bottom-nav shell
    │       │   ├── customer_dashboard_screen.dart
    │       │   ├── customer_map_screen.dart       # Google Maps + nearby pumps
    │       │   ├── customer_orders_screen.dart
    │       │   ├── customer_profile_screen.dart
    │       │   ├── edit_profile_screen.dart
    │       │   ├── manual_location_screen.dart
    │       │   ├── order_creation_screen.dart
    │       │   └── order_tracking_screen.dart
    │       └── owner/
    │           ├── owner_home_screen.dart         # Bottom-nav shell
    │           ├── owner_orders_screen.dart
    │           ├── owner_analytics_screen.dart    # Revenue & order analytics
    │           ├── owner_pumps_screen.dart
    │           ├── owner_profile_screen.dart
    │           ├── pump_creation_screen.dart
    │           └── pump_update_screen.dart
    ├── android/                    # Android platform layer
    ├── ios/                        # iOS platform layer
    ├── web/                        # Web platform layer
    ├── linux/                      # Linux platform layer
    ├── macos/                      # macOS platform layer
    └── windows/                    # Windows platform layer
```

---

## ⚙️ Features

### 👤 Authentication & Role Management
- JWT-based registration and login
- Role selection at sign-up: **Customer** or **Pump Owner**
- Persistent login via `SharedPreferences` token storage
- Token verification on every app launch
- Role-based UI routing (separate dashboards per role)

### 🗺️ Map & Location (Customer)
- Interactive Google Map with real-time device GPS
- Manual location override (for emulators or areas with poor GPS)
- Adjustable search radius (default 25 km) with visual overlay circle
- Pump markers with tap-to-detail interaction
- "Navigate" shortcut launches external maps app via `url_launcher`

### 🛒 Order Management (Customer)
- Order creation with litres input and live cost breakdown
- Full order history with status badges (`pending`, `accepted`, `delivered`, `cancelled`)
- Per-order detail view with tracking status

### 🔧 Pump Management (Owner)
- Create, update, and delete pump stations with geo-coordinates and fuel price
- View all pumps owned by the authenticated user

### 📋 Order Management (Owner)
- Real-time list of incoming orders for owned pumps
- Accept or reject orders with a single tap
- Mark orders as delivered

### 📊 Analytics Dashboard (Owner)
- Total orders, total revenue, average order value
- Orders and revenue for the current month
- Recent orders summary (last 5)
- Monthly breakdown data for trend analysis

### 👤 Profile Management (Both Roles)
- View and edit name and email
- Location coordinates stored per user

---

## 🌐 API Endpoints

### Authentication

| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `POST` | `/api/auth/register` | None | Register a new user |
| `POST` | `/api/auth/login` | None | Login and receive JWT |
| `GET` | `/api/auth/verify` | Bearer | Validate an existing token |

**POST `/api/auth/register`**
```json
// Request
{
  "name": "Jane Doe",
  "email": "jane@example.com",
  "password": "secret123",
  "role": "customer"         // "customer" | "pump_owner"
}

// Response 201
{
  "message": "User created successfully",
  "token": "<jwt>",
  "user": { "id": "...", "name": "Jane Doe", "email": "jane@example.com", "role": "customer", "lat": 0, "lng": 0 }
}
```

**POST `/api/auth/login`**
```json
// Request
{ "email": "jane@example.com", "password": "secret123" }

// Response 200
{
  "message": "Login successful",
  "token": "<jwt>",
  "user": { "id": "...", "name": "Jane Doe", "email": "jane@example.com", "role": "customer", "lat": 0, "lng": 0 }
}
```

---

### Pumps

| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/api/pumps/nearby?lat=&lng=&radius=` | Bearer | Find pumps within radius (km) |
| `POST` | `/api/pumps` | Bearer (owner) | Create a new pump station |
| `GET` | `/api/pumps/my` | Bearer (owner) | List owner's pump stations |
| `PUT` | `/api/pumps/:id` | Bearer (owner) | Update pump details |
| `DELETE` | `/api/pumps/:id` | Bearer (owner) | Delete a pump station |

**GET `/api/pumps/nearby`**
```
Query params: lat=40.7128&lng=-74.006&radius=10

// Response 200
{
  "pumps": [
    {
      "_id": "...",
      "name": "Shell Station",
      "location": { "type": "Point", "coordinates": [-74.006, 40.7128] },
      "fuelPricePerLitre": 1.5,
      "owner": { "name": "John Smith", "email": "john@example.com" }
    }
  ]
}
```

**POST `/api/pumps`**
```json
// Request (pump_owner only)
{ "name": "My Station", "lat": 40.7128, "lng": -74.006, "fuelPricePerLitre": 1.45 }

// Response 201
{ "pump": { "_id": "...", "name": "My Station", ... } }
```

---

### Orders

| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `POST` | `/api/orders` | Bearer (customer) | Place a new fuel order |
| `GET` | `/api/orders/my` | Bearer | List orders (role-filtered) |
| `GET` | `/api/orders/:id` | Bearer | Get a specific order |
| `PUT` | `/api/orders/:id` | Bearer | Update order status |

**POST `/api/orders`**
```json
// Request
{ "pumpId": "...", "litres": 20, "customerLat": 40.71, "customerLng": -74.01 }

// Response 201
{
  "order": {
    "_id": "...",
    "litres": 20,
    "fuelCost": 30.0,
    "deliveryDistanceKm": 5,
    "deliveryCharge": 10.0,
    "totalAmount": 40.0,
    "status": "pending",
    "createdAt": "2024-01-15T10:00:00.000Z"
  }
}
```

**PUT `/api/orders/:id`**
```json
// Request
{ "status": "accepted" }   // "pending" | "accepted" | "delivered" | "cancelled"

// Response 200
{ "order": { "_id": "...", "status": "accepted", ... } }
```

---

### Users

| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/api/users/profile` | Bearer | Fetch current user profile |
| `PUT` | `/api/users/profile` | Bearer | Update name / email |
| `PUT` | `/api/users/location` | Bearer | Update stored GPS coordinates |

---

### Utility

| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `POST` | `/api/seed` | None | Seed demo pump owner and stations |

---

## 🔌 Ports & Services

| Service | Technology | Port |
|---------|-----------|------|
| REST API | Node.js / Express | `5001` |
| Database | MongoDB | `27017` |
| Flutter App (Android Emulator → backend) | — | `10.0.2.2:5001` |
| Flutter App (Physical Device → backend) | — | `<your-machine-IP>:5001` |

---

## 🔐 Environment Variables

The backend uses `dotenv`. Create a `.env` file inside the `backend/` directory:

| Variable | Description | Example |
|----------|-------------|---------|
| `PORT` | Port the Express server listens on | `5001` |
| `MONGO_URI` | MongoDB connection string | `mongodb://localhost:27017/refulex` |
| `JWT_SECRET` | Secret key for signing JWTs | `change-me-to-a-long-random-string` |

> ⚠️ The current codebase hard-codes `mongodb://localhost:27017/refulex` and `'your-secret-key'` directly in `server.js`. **Before deploying to any non-local environment, replace these with environment variable references and set a strong `JWT_SECRET`.**

---

## 🚀 Getting Started

### Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| [Node.js](https://nodejs.org/) | ≥ 18 | Backend runtime |
| [npm](https://www.npmjs.com/) | ≥ 9 | Backend package manager |
| [MongoDB](https://www.mongodb.com/try/download/community) | ≥ 6 | Database |
| [Flutter SDK](https://docs.flutter.dev/get-started/install) | ≥ 3.4.4 | Mobile framework |
| Android Studio / Xcode | Latest | Android / iOS development |
| Google Maps API Key | — | Map rendering in the app |

---

### Installation

#### 1. Clone the repository

```bash
git clone https://github.com/JasmitaVekariya/Refulex_flutter.git
cd Refulex_flutter
```

#### 2. Backend setup

```bash
cd backend
npm install
```

Create `backend/.env`:
```env
PORT=5001
JWT_SECRET=replace-with-a-strong-random-secret
```

#### 3. Flutter frontend setup

```bash
cd ../frontend
flutter pub get
```

---

### Running the Project

#### Start MongoDB

```bash
# macOS / Linux (Homebrew)
brew services start mongodb-community

# or run directly
mongod --dbpath /data/db
```

#### Start the backend

```bash
cd backend
npm start
# Server running on http://localhost:5001
```

Optional — seed demo data:
```bash
curl -X POST http://localhost:5001/api/seed
```

#### Run the Flutter app

```bash
cd frontend
flutter run
```

> **Android Emulator:** The app is pre-configured to reach the backend at `10.0.2.2:5001` (the emulator's alias for `localhost`).
>
> **Physical Device:** Update the `baseUrl` constant in `frontend/lib/services/auth_service.dart` to your machine's local IP address, e.g. `http://192.168.1.x:5001/api`.

#### Configure Google Maps

1. Obtain an API key from the [Google Cloud Console](https://console.cloud.google.com/) with the **Maps SDK for Android** and **Maps SDK for iOS** enabled.
2. **Android:** Replace `YOUR_GOOGLE_MAPS_API_KEY` in `frontend/android/app/src/main/AndroidManifest.xml`.
3. **iOS:** Add the key to `frontend/ios/Runner/AppDelegate.swift` via `GMSServices.provideAPIKey("YOUR_KEY")`.

---

## 🧪 Testing

### Test Accounts

After running the seed endpoint, the following demo accounts are available:

| Role | Email | Password |
|------|-------|----------|
| Pump Owner | `owner@test.com` | `password123` |
| Customer | Create via Register screen | — |

### Manual API Testing (Postman / curl)

**Register a customer:**
```bash
curl -X POST http://localhost:5001/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"name":"Test User","email":"test@example.com","password":"pass1234","role":"customer"}'
```

**Login and capture the token:**
```bash
TOKEN=$(curl -s -X POST http://localhost:5001/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"pass1234"}' | jq -r '.token')
```

**Find nearby pumps:**
```bash
curl -H "Authorization: Bearer $TOKEN" \
  "http://localhost:5001/api/pumps/nearby?lat=40.7128&lng=-74.006&radius=10"
```

**Place an order:**
```bash
curl -X POST http://localhost:5001/api/orders \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"pumpId":"<pump_id>","litres":20,"customerLat":40.71,"customerLng":-74.01}'
```

### Flutter Widget Tests

```bash
cd frontend
flutter test
```

---

## 🛠️ Troubleshooting

| Issue | Cause | Fix |
|-------|-------|-----|
| `Network error` on Android Emulator | Wrong backend URL | Ensure `baseUrl` in `auth_service.dart` is `http://10.0.2.2:5001/api` |
| `Network error` on Physical Device | Backend IP not set | Change `baseUrl` to `http://<your-LAN-IP>:5001/api` |
| Map not rendering | Missing API key | Add a valid Google Maps API key to `AndroidManifest.xml` |
| `MongoServerError: connect ECONNREFUSED` | MongoDB not running | Start MongoDB with `mongod` |
| `Invalid token` on app restart | JWT expired | Log out and log in again; default expiry is 7 days |
| `Only pump owners can create pumps` (403) | Wrong role | Register with `role: "pump_owner"` or use the owner test account |
| Location permission denied | OS permission not granted | Accept the location permission prompt, or enable in device settings |
| Pumps not showing on map | No pumps in radius or wrong coordinates | Run `/api/seed` and ensure your emulator location is set to New York (40.71, -74.01) |

---

## 📈 Future Improvements

- **Real-time order updates** — WebSocket or SSE push notifications so both parties see status changes instantly without polling.
- **Accurate delivery distance** — Integrate Google Distance Matrix API to replace the current fixed 5 km placeholder.
- **Payment integration** — Stripe or Razorpay for in-app payment processing.
- **Push notifications** — Firebase Cloud Messaging (FCM) to alert customers when their order is accepted or delivered.
- **Admin dashboard** — Web-based panel for platform-level oversight, user management, and dispute resolution.
- **Driver / delivery agent role** — Extend the role system with a dedicated driver interface for last-mile tracking.
- **Order rating & reviews** — Post-delivery feedback loop for pump quality and service.
- **Multi-fuel type support** — Petrol, diesel, LPG — with per-type pricing on each pump.
- **Docker Compose setup** — Single command to spin up MongoDB + backend together.
- **CI/CD pipeline** — Automated build, test, and deployment workflow.

---

## 🤝 Contribution Guidelines

Contributions are welcome! Please follow these steps:

1. **Fork** the repository and create a feature branch:
   ```bash
   git checkout -b feature/your-feature-name
   ```
2. **Commit** your changes with a clear message:
   ```bash
   git commit -m "feat: add delivery distance calculation via Google Maps API"
   ```
3. **Push** to your fork and open a **Pull Request** against `main`.
4. Ensure your PR:
   - Describes what problem it solves
   - Does not break existing functionality
   - Follows the existing code style

---

## 📜 License

This project is licensed under the **MIT License**.

```
MIT License

Copyright (c) 2024 Jasmita Vekariya

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

*Happy refuelling! 🚗⛽*
