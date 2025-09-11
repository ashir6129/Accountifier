// routes/bankRoutes.js
const express = require('express');
const router = express.Router();

const banks = [
  { code: '001', name: 'Bank A', subdivision: 'Sub A1' },
  { code: '002', name: 'Bank B', subdivision: 'Sub B1' },
  { code: '003', name: 'Bank C', subdivision: 'Sub C1' },
];

router.get('/', (req, res) => {
  res.json(banks);
});

module.exports = router;
