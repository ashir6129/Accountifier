const { db } = require("../config/firebase");

const banks = [
  { bankCode: "01953", bankName: "ABL Online", subdivisions: ["26911"] },
  { bankCode: "01983", bankName: "ABL Online New", subdivisions: ["26911"] },
  { bankCode: "02101", bankName: "HBL Bank Eidgah", subdivisions: ["26911"] },
  { bankCode: "02176", bankName: "HBL Bank Ashiana", subdivisions: ["26911"] },
  { bankCode: "02983", bankName: "HBL Online", subdivisions: ["26911"] },
  { bankCode: "03131", bankName: "MCB Bank Tank Adda", subdivisions: ["26911"] },
  { bankCode: "04105", bankName: "NBP Tijarat Ganj", subdivisions: ["26911"] },
  { bankCode: "05983", bankName: "OMNI/UBL Online", subdivisions: ["26911"] },
  { bankCode: "11001", bankName: "Allfalah Circular Road", subdivisions: ["26911"] },
  { bankCode: "20301", bankName: "PO DIKhan City", subdivisions: ["26911"] },
  { bankCode: "20307", bankName: "GPO DIKhan", subdivisions: ["26911"] },
  { bankCode: "20342", bankName: "NPO GPO DIKhan", subdivisions: ["26911"] },
  { bankCode: "20343", bankName: "NPO City Dikhan", subdivisions: ["26911"] },
  { bankCode: "20355", bankName: "PO Fort Iqbal DIkhan", subdivisions: ["26911"] },
  { bankCode: "39301", bankName: "Dubai Bank", subdivisions: ["26911"] },
  { bankCode: "45178", bankName: "Tameer Micro Finance", subdivisions: ["26911"] },
  { bankCode: "50302", bankName: "Sindh Circular Road", subdivisions: ["26911"] },
  { bankCode: "03134", bankName: "MCB Bank", subdivisions: ["26912"] },
  { bankCode: "04106", bankName: "NBP Circular Road", subdivisions: ["26912"] },
  { bankCode: "04107", bankName: "NBP Parova Road", subdivisions: ["26912"] },
  { bankCode: "05102", bankName: "UBL Bank Super Market", subdivisions: ["26912"] },
  { bankCode: "11300", bankName: "Alfalah Tank Adda", subdivisions: ["26912"] },
  { bankCode: "14301", bankName: "Al Habib Tank Adda", subdivisions: ["26912"] },
  { bankCode: "17301", bankName: "BOK Tank Adda", subdivisions: ["26912"] },
  { bankCode: "20351", bankName: "PO Small State Tank Adda", subdivisions: ["26912"] },
  { bankCode: "02102", bankName: "HBL Bank Parowa", subdivisions: ["26913"] },
  { bankCode: "02120", bankName: "", subdivisions: ["26913"] },
  { bankCode: "04104", bankName: "", subdivisions: ["26913"] },
  { bankCode: "04110", bankName: "NBP Gomal University", subdivisions: ["26913"] },
  { bankCode: "04114", bankName: "NBP Parowa", subdivisions: ["26913"] },
  { bankCode: "04115", bankName: "NBP Muryali", subdivisions: ["26913"] },
  { bankCode: "05131", bankName: "Fateh Mor", subdivisions: ["26913"] },
  { bankCode: "08131", bankName: "BOP Ramak", subdivisions: ["26913"] },
  { bankCode: "08132", bankName: "BOP Naivela", subdivisions: ["26913"] },
  { bankCode: "14913", bankName: "Al-Habib F/M", subdivisions: ["26913"] },
  { bankCode: "17302", bankName: "BOK Gomal Uni", subdivisions: ["26913"] },
  { bankCode: "20318", bankName: "PO Parova", subdivisions: ["26913"] },
  { bankCode: "20319", bankName: "PO Ramak", subdivisions: ["26913"] },
  { bankCode: "20321", bankName: "PO Gomal University", subdivisions: ["26913"] },
  { bankCode: "20323", bankName: "PO Muryali", subdivisions: ["26913"] },
  { bankCode: "20325", bankName: "PO Zaffarabad Colony", subdivisions: ["26913"] },
  { bankCode: "20347", bankName: "PO Nai Wella DIKhan", subdivisions: ["26913"] },
  { bankCode: "20358", bankName: "PO Jhok Qureshi", subdivisions: ["26913"] },
  { bankCode: "44613", bankName: "Habib Metropolitan Bank", subdivisions: ["26913"] },
  { bankCode: "46300", bankName: "Bank Islami", subdivisions: ["26913"] },
  { bankCode: "50301", bankName: "Sindh Summit Bank", subdivisions: ["26913"] },
  { bankCode: "05104", bankName: "UBL Draban", subdivisions: ["26914"] },
  { bankCode: "20322", bankName: "PO Dera Township", subdivisions: ["26914"] },
  { bankCode: "20336", bankName: "PO Draban", subdivisions: ["26914"] },
  { bankCode: "20338", bankName: "PO Chowdwan", subdivisions: ["26914"] }
];

async function addBanks() {
  try {
    for (const bank of banks) {
      const docRef = db.collection("banks").doc(bank.bankCode);
      await docRef.set(bank);
      console.log(`Added bank: ${bank.bankName || bank.bankCode}`);
    }
    console.log("✅ All banks added successfully!");
    process.exit(0);
  } catch (error) {
    console.error("❌ Error adding banks:", error);
    process.exit(1);
  }
}

addBanks();
