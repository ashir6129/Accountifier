const express = require('express');
const cors = require('cors');
require('dotenv').config();


const app = express();

// ---------- Middleware ---------- //
app.use(express.json());
app.use(cors());

// ---------- Import Routes ---------- //
const cp99Routes = require('./routes/cp99Routes');
const cp100Routes = require('./routes/cp100Routes');
const remittanceRoutes = require('./routes/remittanceRoutes');
const bankRoutes = require('./routes/bankRoutes');

// ---------- Use Routes ---------- //
app.use('/api/cp99', cp99Routes);
app.use('/api/cp100', cp100Routes);   // ✅ Added CP100 route
app.use('/api/banks', bankRoutes);
app.use('/api/remittance', remittanceRoutes);   // ✅ Added CP100 route

// ---------- Default Route ---------- //
app.get('/', (req, res) => {
  res.send('✅ Accountifier Backend is running...');
});

// ---------- Error Handler ---------- //
const errorHandler = require('./middleware/errorHandler');
app.use(errorHandler);

// ---------- Start Server ---------- //
const PORT = process.env.PORT || 5000;
app.listen(PORT, () =>
  console.log(`🚀 Server running on port ${PORT}`)
);

