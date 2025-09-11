const { db } = require("../config/firebase");
const PDFDocument = require("pdfkit");

// ---------- Helper Functions ---------- //

// Format date to dd/mm/yy
function formatDateToDDMMYY(dateStr) {
  if (!dateStr) return "";
  const cleanDateStr = dateStr.replace(/-/g, "/");
  const parts = cleanDateStr.split("/");
  if (parts.length >= 3) return `${parts[0]}/${parts[1]}/${parts[2]}`;
  const date = new Date(dateStr);
  if (isNaN(date)) return dateStr;
  const day = String(date.getDate()).padStart(2, "0");
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const year = String(date.getFullYear()).slice(-2);
  return `${day}/${month}/${year}`;
}

// Get Month-Year folder (e.g., Aug-2025)
function getMonthYearFolder(paymentDateStr) {
  if (!paymentDateStr) return "Unknown-Month";
  const cleanDateStr = paymentDateStr.replace(/-/g, "/");
  const parts = cleanDateStr.split("/"); // dd/mm/yy
  if (parts.length < 3) return "Unknown-Month";

  const monthNum = parseInt(parts[1], 10);
  const year = "20" + parts[2];
  const monthNames = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"];
  const monthName = monthNames[monthNum - 1] || "Unknown";
  return `${monthName}-${year}`;
}

// ---------- Field Sequence ---------- //
const fieldSequence = [
  "Bank Code",
  "Sub Division Code",
  "Bank Name",
  "Data No",
  "Data Date",
  "Payment Date",
  "Main Date",
  "Scroll Count",
  "Total Amount",
  "Remarks"
];

// ---------- Controller Functions ---------- //

// Save CP100 rows
exports.saveCP100 = async (req, res) => {
  try {
    console.log("💾 Saving CP100 rows...");
    const { bankCode, subdivision, bankName, rows } = req.body;

    if (!Array.isArray(rows) || rows.length === 0) {
      console.log("⚠️ No rows provided to save.");
      return res.status(400).json({ error: "Rows are required" });
    }

    const savedIds = [];

    for (const row of rows) {
      const rawPaymentDate = row["Payment Date"] || "";
      const formattedPaymentDate = formatDateToDDMMYY(rawPaymentDate);
      const monthYearFolder = getMonthYearFolder(formattedPaymentDate);

      console.log(`➡️ Saving row for Payment Date: ${formattedPaymentDate}, Month Folder: ${monthYearFolder}`);

      const monthRef = db.collection("cp100").doc(monthYearFolder).collection("docs");
      const snapshot = await monthRef
        .where("Payment Date", "==", formattedPaymentDate)
        .get();

      const counter = snapshot.size + 1;
      const docId = `${rawPaymentDate.replace(/\//g, "-")}-${counter}`;
      const docRef = monthRef.doc(docId);

      const rowData = {};
      fieldSequence.forEach(f => {
        if (f === "Bank Code") rowData[f] = bankCode || "";
        else if (f === "Sub Division Code") rowData[f] = subdivision || "";
        else if (f === "Bank Name") rowData[f] = bankName || "";
        else if (f === "Payment Date") rowData[f] = formattedPaymentDate;
        else if (f === "Receiving Date") rowData[f] = formatDateToDDMMYY(row["Receiving Date"] || row["Receiving"] || "");
        else if (f === "Total Amount") rowData[f] = parseFloat(row[f] || 0);
        else if (f === "Scroll Count") rowData[f] = parseInt(row[f] || 0);
        else rowData[f] = row[f] || "";
      });

      rowData["createdAt"] = new Date();
      await docRef.set(rowData);
      savedIds.push(`${monthYearFolder}/${docId}`);
      console.log(`✅ Row saved: ${monthYearFolder}/${docId}`);
    }

    res.status(201).json({ message: "Rows saved successfully", ids: savedIds });
  } catch (error) {
    console.error("❌ Error saving CP100 rows:", error);
    res.status(500).json({ error: error.message });
  }
};

// Fetch all CP100 rows
exports.getAllCP100 = async (req, res) => {
  try {
    console.log("📥 Fetching all CP100 rows...");
    const cp100Snapshot = await db.collection("cp100").get();
    let allRows = [];

    for (const monthDoc of cp100Snapshot.docs) {
      console.log(`➡️ Processing month folder: ${monthDoc.id}`);
      const entriesSnapshot = await db
        .collection("cp100")
        .doc(monthDoc.id)
        .collection("docs")
        .orderBy("Payment Date", "asc")
        .get();

      const monthRows = entriesSnapshot.docs.map(doc => ({
        id: `${monthDoc.id}/${doc.id}`,
        ...doc.data()
      }));

      allRows = allRows.concat(monthRows);
    }

    // Sort by Payment Date
    allRows.sort((a, b) => {
      const [d1, m1, y1] = (a["Payment Date"] || "01/01/00").split("/").map(Number);
      const [d2, m2, y2] = (b["Payment Date"] || "01/01/00").split("/").map(Number);
      return new Date(2000 + y1, m1 - 1, d1) - new Date(2000 + y2, m2 - 1, d2);
    });

    console.log(`✅ Total rows fetched: ${allRows.length}`);
    res.json(allRows);
  } catch (error) {
    console.error("❌ Error fetching CP100 rows:", error);
    res.status(500).json({ error: error.message });
  }
};

// Delete a row
exports.deleteCP100 = async (req, res) => {
  try {
    const fullId = req.params.id; // Month-Year/DocId
    console.log(`🗑️ Deleting CP100 row: ${fullId}`);
    const [monthFolder, docId] = fullId.split("/");

    const docRef = db.collection("cp100")
                     .doc(monthFolder)
                     .collection("docs")
                     .doc(docId);

    const docSnap = await docRef.get();
    if (!docSnap.exists) {
      console.log("⚠️ Row not found for deletion.");
      return res.status(404).json({ error: "Row not found" });
    }

    await docRef.delete();
    console.log("✅ Row deleted successfully.");
    res.json({ message: "Row deleted successfully" });
  } catch (error) {
    console.error("❌ Error deleting CP100 row:", error);
    res.status(500).json({ error: error.message });
  }
};

// Generate PDF report
exports.getCP100PDF = async (req, res) => {
  try {
    console.log("📄 Starting PDF generation for CP100...");

    const cp100Snapshot = await db.collection("cp100").get();
    console.log(`🔹 Found ${cp100Snapshot.size} month folders in CP100 collection.`);

    let allRows = [];

    for (const monthDoc of cp100Snapshot.docs) {
      console.log(`➡️ Processing month folder: ${monthDoc.id}`);
      const entriesSnapshot = await db
        .collection("cp100")
        .doc(monthDoc.id)
        .collection("docs")
        .orderBy("Payment Date", "asc")
        .get();

      console.log(`   🔸 Found ${entriesSnapshot.size} entries in ${monthDoc.id}`);

      const monthRows = entriesSnapshot.docs.map(doc => ({
        id: `${monthDoc.id}/${doc.id}`,
        ...doc.data()
      }));

      allRows = allRows.concat(monthRows);
    }

    if (allRows.length === 0) {
      console.log("⚠️ No CP100 rows found to generate PDF.");
      return res.status(404).json({ error: "No data found" });
    }

    console.log(`✅ Total rows to include in PDF: ${allRows.length}`);

    const doc = new PDFDocument({ margin: 30 });
    let buffers = [];
    doc.on("data", buffers.push.bind(buffers));
    doc.on("end", () => {
      const pdfData = Buffer.concat(buffers);
      res.setHeader("Content-Type", "application/pdf");
      res.setHeader("Content-Disposition", "attachment; filename=cp100_report.pdf");
      console.log("📄 PDF generated successfully, sending response.");
      res.send(pdfData);
    });

    doc.fontSize(18).text("CP100 Report", { align: "center" });
    doc.moveDown();
    doc.fontSize(12).text(fieldSequence.join(" | "));
    doc.moveDown();

    allRows.forEach(row => {
      const rowText = fieldSequence.map(f => row[f] ?? "").join(" | ");
      doc.text(rowText);
    });

    doc.end();
  } catch (error) {
    console.error("❌ Error generating CP100 PDF:", error);
    res.status(500).json({ error: error.message });
  }
};
