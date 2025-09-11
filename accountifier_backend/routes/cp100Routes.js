const express = require("express");
const router = express.Router();
const { saveCP100, getAllCP100, deleteCP100, getCP100PDF } = require("../controllers/cp100Controller");

// 🔹 Debug: check imported functions
console.log("CP100 Controller functions:", {
  saveCP100,
  getAllCP100,
  deleteCP100,
  getCP100PDF,
});

// Save rows
if (typeof saveCP100 === "function") router.post("/", saveCP100);
else console.error("saveCP100 is not a function");

if (typeof getAllCP100 === "function") router.get("/", getAllCP100);
else console.error("getAllCP100 is not a function");

if (typeof deleteCP100 === "function") router.delete("/:id", deleteCP100);
else console.error("deleteCP100 is not a function");

if (typeof getCP100PDF === "function") router.get("/pdf", getCP100PDF);
else console.error("getCP100PDF is not a function");

module.exports = router;
