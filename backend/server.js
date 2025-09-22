const express = require('express');
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const cors = require('cors');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 5001;

// Middleware
app.use(cors());
app.use(express.json());

// Connect to MongoDB
mongoose.connect('mongodb://localhost:27017/refulex', {
  useNewUrlParser: true,
  useUnifiedTopology: true,
});

// User Schema
const userSchema = new mongoose.Schema({
  name: { type: String, required: true },
  email: { type: String, required: true, unique: true },
  password: { type: String, required: true },
  role: { type: String, enum: ['customer', 'pump_owner'], default: 'customer' },
  lat: { type: Number, default: 0 },
  lng: { type: Number, default: 0 },
});

const User = mongoose.model('User', userSchema);

// Pump Schema
const pumpSchema = new mongoose.Schema({
  owner: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  name: { type: String, required: true },
  location: {
    type: { type: String, enum: ['Point'], default: 'Point' },
    coordinates: { type: [Number], required: true }
  },
  fuelPricePerLitre: { type: Number, required: true },
});

pumpSchema.index({ location: '2dsphere' });
const Pump = mongoose.model('Pump', pumpSchema);

// Order Schema
const orderSchema = new mongoose.Schema({
  customer: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  pump: { type: mongoose.Schema.Types.ObjectId, ref: 'Pump', required: true },
  litres: { type: Number, required: true },
  fuelCost: { type: Number, required: true },
  deliveryDistanceKm: { type: Number, required: true },
  deliveryCharge: { type: Number, required: true },
  totalAmount: { type: Number, required: true },
  customerLocation: {
    type: { type: String, enum: ['Point'], default: 'Point' },
    coordinates: { type: [Number], required: true }
  },
  status: { type: String, enum: ['pending', 'accepted', 'delivered', 'cancelled'], default: 'pending' },
  createdAt: { type: Date, default: Date.now }
});

const Order = mongoose.model('Order', orderSchema);

// Auth middleware
const auth = (req, res, next) => {
  const token = req.header('Authorization')?.replace('Bearer ', '');
  if (!token) return res.status(401).json({ message: 'No token provided' });
  
  try {
    const decoded = jwt.verify(token, 'your-secret-key');
    req.user = decoded;
    next();
  } catch (error) {
    res.status(401).json({ message: 'Invalid token' });
  }
};

// Routes

// Register
app.post('/api/auth/register', async (req, res) => {
  try {
    const { name, email, password, role } = req.body;
    
    // Check if user exists
    const existingUser = await User.findOne({ email });
    if (existingUser) {
      return res.status(400).json({ message: 'User already exists' });
    }
    
    // Hash password
    const hashedPassword = await bcrypt.hash(password, 10);
    
    // Create user
    const user = new User({
      name,
      email,
      password: hashedPassword,
      role: role || 'customer'
    });
    
    await user.save();
    
    // Generate token
    const token = jwt.sign(
      { id: user._id, email: user.email, role: user.role },
      'your-secret-key',
      { expiresIn: '7d' }
    );
    
    res.status(201).json({
      message: 'User created successfully',
      token,
      user: {
        id: user._id,
        name: user.name,
        email: user.email,
        role: user.role,
        lat: user.lat,
        lng: user.lng
      }
    });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Login
app.post('/api/auth/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    
    // Find user
    const user = await User.findOne({ email });
    if (!user) {
      return res.status(400).json({ message: 'Invalid credentials' });
    }
    
    // Check password
    const isMatch = await bcrypt.compare(password, user.password);
    if (!isMatch) {
      return res.status(400).json({ message: 'Invalid credentials' });
    }
    
    // Generate token
    const token = jwt.sign(
      { id: user._id, email: user.email, role: user.role },
      'your-secret-key',
      { expiresIn: '7d' }
    );
    
    res.json({
      message: 'Login successful',
      token,
      user: {
        id: user._id,
        name: user.name,
        email: user.email,
        role: user.role,
        lat: user.lat,
        lng: user.lng
      }
    });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Verify token
app.get('/api/auth/verify', auth, async (req, res) => {
  try {
    // If we reach here, the token is valid (auth middleware passed)
    res.json({
      message: 'Token is valid',
      user: {
        id: req.user.id,
        name: req.user.name,
        email: req.user.email,
        role: req.user.role,
        lat: req.user.lat,
        lng: req.user.lng
      }
    });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Get nearby pumps
app.get('/api/pumps/nearby', auth, async (req, res) => {
  try {
    const { lat, lng, radius = 10 } = req.query;
    
    if (!lat || !lng) {
      return res.status(400).json({ message: 'Latitude and longitude are required' });
    }
    
    const pumps = await Pump.find({
      location: {
        $near: {
          $geometry: {
            type: 'Point',
            coordinates: [parseFloat(lng), parseFloat(lat)]
          },
          $maxDistance: radius * 1000 // Convert km to meters
        }
      }
    }).populate('owner', 'name email');
    
    res.json({ pumps });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Create pump (for pump owners)
app.post('/api/pumps', auth, async (req, res) => {
  try {
    const { name, lat, lng, fuelPricePerLitre } = req.body;
    
    if (req.user.role !== 'pump_owner') {
      return res.status(403).json({ message: 'Only pump owners can create pumps' });
    }
    
    const pump = new Pump({
      owner: req.user.id,
      name,
      location: {
        type: 'Point',
        coordinates: [parseFloat(lng), parseFloat(lat)]
      },
      fuelPricePerLitre
    });
    
    await pump.save();
    await pump.populate('owner', 'name email');
    
    res.status(201).json({ pump });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Get my pumps (for pump owners)
app.get('/api/pumps/my', auth, async (req, res) => {
  try {
    if (req.user.role !== 'pump_owner') {
      return res.status(403).json({ message: 'Only pump owners can view their pumps' });
    }
    
    const pumps = await Pump.find({ owner: req.user.id })
      .populate('owner', 'name email');
    
    res.json({ pumps });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Update pump
app.put('/api/pumps/:id', auth, async (req, res) => {
  try {
    const pumpId = req.params.id;
    const { name, lat, lng, fuelPricePerLitre } = req.body;

    const pump = await Pump.findById(pumpId);
    if (!pump) {
      return res.status(404).json({ message: 'Pump not found' });
    }

    if (pump.owner.toString() !== req.user.id) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    const updateData = {};
    if (name) updateData.name = name;
    if (lat !== undefined && lng !== undefined) {
      updateData.location = {
        type: 'Point',
        coordinates: [parseFloat(lng), parseFloat(lat)]
      };
    }
    if (fuelPricePerLitre !== undefined) updateData.fuelPricePerLitre = parseFloat(fuelPricePerLitre);

    const updatedPump = await Pump.findByIdAndUpdate(
      pumpId, 
      updateData, 
      { new: true }
    ).populate('owner', 'name email');

    res.json({ pump: updatedPump, message: 'Pump updated successfully' });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Delete pump
app.delete('/api/pumps/:id', auth, async (req, res) => {
  try {
    const pumpId = req.params.id;

    const pump = await Pump.findById(pumpId);
    if (!pump) {
      return res.status(404).json({ message: 'Pump not found' });
    }

    if (pump.owner.toString() !== req.user.id) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    await Pump.findByIdAndDelete(pumpId);
    res.json({ message: 'Pump deleted successfully' });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Create order
app.post('/api/orders', auth, async (req, res) => {
  try {
    const { pumpId, litres, customerLat, customerLng } = req.body;
    
    const pump = await Pump.findById(pumpId);
    if (!pump) {
      return res.status(404).json({ message: 'Pump not found' });
    }
    
    // Calculate costs
    const fuelCost = litres * pump.fuelPricePerLitre;
    const deliveryDistanceKm = 5; // Simplified calculation
    const deliveryCharge = deliveryDistanceKm * 2; // $2 per km
    const totalAmount = fuelCost + deliveryCharge;
    
    const order = new Order({
      customer: req.user.id,
      pump: pumpId,
      litres,
      fuelCost,
      deliveryDistanceKm,
      deliveryCharge,
      totalAmount,
      customerLocation: {
        type: 'Point',
        coordinates: [parseFloat(customerLng), parseFloat(customerLat)]
      }
    });
    
    await order.save();
    await order.populate('pump', 'name fuelPricePerLitre');
    await order.populate('customer', 'name email');
    
    res.status(201).json({ order });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Get user orders
app.get('/api/orders/my', auth, async (req, res) => {
  try {
    let orders;
    
    if (req.user.role === 'customer') {
      // For customers, get their orders
      orders = await Order.find({ customer: req.user.id })
        .populate('pump', 'name fuelPricePerLitre')
        .sort({ createdAt: -1 });
    } else if (req.user.role === 'pump_owner') {
      // For pump owners, get orders for their pumps
      const myPumps = await Pump.find({ owner: req.user.id });
      const pumpIds = myPumps.map(pump => pump._id);
      
      orders = await Order.find({ pump: { $in: pumpIds } })
        .populate('pump', 'name fuelPricePerLitre')
        .populate('customer', 'name email')
        .sort({ createdAt: -1 });
    }
    
    res.json({ orders });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Get order by ID
app.get('/api/orders/:id', auth, async (req, res) => {
  try {
    const orderId = req.params.id;
    
    const order = await Order.findById(orderId)
      .populate('pump', 'name fuelPricePerLitre')
      .populate('customer', 'name email');
    
    if (!order) {
      return res.status(404).json({ message: 'Order not found' });
    }
    
    // Check if user is authorized to view this order
    if (req.user.role === 'customer' && order.customer._id.toString() !== req.user.id) {
      return res.status(403).json({ message: 'Not authorized' });
    }
    
    if (req.user.role === 'pump_owner' && order.pump.owner.toString() !== req.user.id) {
      return res.status(403).json({ message: 'Not authorized' });
    }
    
    res.json({ order });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Update order status
app.put('/api/orders/:id', auth, async (req, res) => {
  try {
    const { status } = req.body;
    const orderId = req.params.id;
    
    const order = await Order.findById(orderId).populate('pump');
    
    if (!order) {
      return res.status(404).json({ message: 'Order not found' });
    }
    
    // Check if user is authorized to update this order
    if (req.user.role === 'customer' && order.customer.toString() !== req.user.id) {
      return res.status(403).json({ message: 'Not authorized' });
    }
    
    if (req.user.role === 'pump_owner' && order.pump.owner.toString() !== req.user.id) {
      return res.status(403).json({ message: 'Not authorized' });
    }
    
    order.status = status;
    await order.save();
    
    res.json({ order });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Update user location
app.put('/api/users/location', auth, async (req, res) => {
  try {
    const { lat, lng } = req.body;
    
    await User.findByIdAndUpdate(req.user.id, { lat, lng });
    
    res.json({ message: 'Location updated successfully' });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Get user profile
app.get('/api/users/profile', auth, async (req, res) => {
  try {
    const user = await User.findById(req.user.id).select('-password');
    
    if (!user) {
      return res.status(404).json({ message: 'User not found' });
    }
    
    res.json({ user });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Update user profile
app.put('/api/users/profile', auth, async (req, res) => {
  try {
    const { name, email } = req.body;
    
    // Check if email is already taken by another user
    if (email) {
      const existingUser = await User.findOne({ email, _id: { $ne: req.user.id } });
      if (existingUser) {
        return res.status(400).json({ message: 'Email already taken' });
      }
    }
    
    const updateData = {};
    if (name) updateData.name = name;
    if (email) updateData.email = email;
    
    const updatedUser = await User.findByIdAndUpdate(
      req.user.id, 
      updateData, 
      { new: true }
    ).select('-password');
    
    res.json({ user: updatedUser, message: 'Profile updated successfully' });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Seed some test data
app.post('/api/seed', async (req, res) => {
  try {
    // Create test pump owner
    const pumpOwner = new User({
      name: 'Test Pump Owner',
      email: 'owner@test.com',
      password: await bcrypt.hash('password123', 10),
      role: 'pump_owner'
    });
    await pumpOwner.save();
    
    // Create test pumps
    const pumps = [
      {
        owner: pumpOwner._id,
        name: 'Shell Station',
        location: { type: 'Point', coordinates: [-74.006, 40.7128] },
        fuelPricePerLitre: 1.5
      },
      {
        owner: pumpOwner._id,
        name: 'BP Station',
        location: { type: 'Point', coordinates: [-74.010, 40.7150] },
        fuelPricePerLitre: 1.4
      }
    ];
    
    await Pump.insertMany(pumps);
    
    res.json({ message: 'Test data created successfully' });
  } catch (error) {
    res.status(500).json({ message: 'Server error', error: error.message });
  }
});

// Start server
app.listen(PORT, '0.0.0.0', () => {
  console.log(`Server running on port ${PORT}`);
});
