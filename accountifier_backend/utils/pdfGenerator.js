// utils/pdfGenerator.js
const PDFDocument = require('pdfkit');

function generateComparisonPDF(cp99Data, cp100Data, remittanceData, res) {
  const doc = new PDFDocument();
  
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', 'attachment; filename=comparison.pdf');

  doc.pipe(res);

  doc.fontSize(16).text('Comparison Report', { align: 'center' });
  doc.moveDown();

  doc.fontSize(12).text('CP-99 Data:');
  doc.text(JSON.stringify(cp99Data, null, 2));
  doc.moveDown();

  doc.text('CP-100 Data:');
  doc.text(JSON.stringify(cp100Data, null, 2));
  doc.moveDown();

  doc.text('Remittance Data:');
  doc.text(JSON.stringify(remittanceData, null, 2));

  doc.end();
}

module.exports = { generateComparisonPDF };
