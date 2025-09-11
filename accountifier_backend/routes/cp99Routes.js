const express = require("express");
const router = express.Router();
const { saveCP99, getAllCP99, deleteCP99, getCP99PDF } = require("../controllers/cp99Controller");

// 🔹 Debug: check imported functions
console.log("CP99 Controller functions:", {
  saveCP99,
  getAllCP99,
  deleteCP99,
  getCP99PDF,
});

// Save rows
if (typeof saveCP99 === "function") router.post("/", saveCP99);
else console.error("saveCP99 is not a function");

if (typeof getAllCP99 === "function") router.get("/", getAllCP99);
else console.error("getAllCP99 is not a function");

if (typeof deleteCP99 === "function") router.delete("/:id", deleteCP99);
else console.error("deleteCP99 is not a function");

if (typeof getCP99PDF === "function") router.get("/pdf", getCP99PDF);
else console.error("getCP99PDF is not a function");

module.exports = router;


