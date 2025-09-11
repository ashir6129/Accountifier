const express = require("express");
const router = express.Router();
const { saveremittance, getAllremittance, deleteremittance, getremittancePDF } = require("../controllers/remittanceController");

// 🔹 Debug: check imported functions
console.log("remittance Controller functions:", {
  saveremittance,
  getAllremittance,
  deleteremittance,
  getremittancePDF,
});

// Save rows
if (typeof saveremittance === "function") router.post("/", saveremittance);
else console.error("saveremittance is not a function");

if (typeof getAllremittance === "function") router.get("/", getAllremittance);
else console.error("getAllremittance is not a function");

if (typeof deleteremittance === "function") router.delete("/:id", deleteremittance);
else console.error("deleteremittance is not a function");

if (typeof getremittancePDF === "function") router.get("/pdf", getremittancePDF);
else console.error("getremittancePDF is not a function");

module.exports = router;
