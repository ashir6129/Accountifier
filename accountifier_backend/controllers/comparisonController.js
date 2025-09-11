// controllers/cp99Controller.js
const { db, admin } = require('../config/firebase');

/**
 * Increment a counter in Firestore and return a formatted Data No.
 * Result format: CP99-<YYYY>-<4-digit-seq>
 */
async function generateCP99DataNo() {
  const counterRef = db.collection('counters').doc('cp99');

  const seq = await db.runTransaction(async (tx) => {
    const snap = await tx.get(counterRef);
    const next = (snap.exists && typeof snap.data().seq === 'number')
      ? snap.data().seq + 1
      : 1;
    tx.set(counterRef, { seq: next }, { merge: true });
    return next;
  });

  const year = new Date().getFullYear();
  const padded = String(seq).padStart(4, '0');
  return `CP99-${year}-${padded}`;
}

/**
 * Optional: fetch bank info from Firestore (collection: banks, docId=bankCode)
 * Expected doc example:
 *   banks/02101 => { bankName: "National Bank", branchName: "Peshawar Saddar" }
 */
async function getBankInfo(bankCode) {
  try {
    const doc = await db.collection('banks').doc(bankCode).get();
    if (doc.exists) {
      const data = doc.data();
      return {
        bankName: data.bankName || '',
        branchName: data.branchName || '',
      };
    }
  } catch (e) {
    // ignore lookup failure; will fall back to empty names
  }
  return { bankName: '', branchName: '' };
}

/**
 * POST /api/cp99/add
 * Body:
 * {
 *   "bankCode": "02101",
 *   "subdivisionCode": "26911",
 *   "paymentDate": "2025-08-21",   // Scroll Date (YYYY-MM-DD)
 *   "receivedDate": "2025-08-22",  // When company received info
 *   "scrollCount": 12,
 *   "amount": 500000,
 *   "remarks": "optional"
 * }
 */
exports.createCP99 = async (req, res) => {
  try {
    const {
      bankCode,
      subdivisionCode,
      paymentDate,
      receivedDate,
      scrollCount,
      amount,
      remarks = '',
    } = req.body || {};

    // Basic validation
    const required = { bankCode, subdivisionCode, paymentDate, receivedDate, scrollCount, amount };
    for (const [k, v] of Object.entries(required)) {
      if (v === undefined || v === null || v === '') {
        return res.status(400).json({ message: `Field '${k}' is required.` });
      }
    }

    // Allowed subdivisions (you said there are 4)
    const allowedSubs = ['26911', '26912', '26913', '26914'];
    if (!allowedSubs.includes(String(subdivisionCode))) {
      return res.status(400).json({ message: `Invalid subdivisionCode. Allowed: ${allowedSubs.join(', ')}` });
    }

    // Prepare computed fields
    const dataNo = await generateCP99DataNo();
    const { bankName, branchName } = await getBankInfo(String(bankCode));

    // Convert dates to Firestore Timestamps (store raw too if you like)
    const paymentTs = admin.firestore.Timestamp.fromDate(new Date(`${paymentDate}T00:00:00`));
    const receivedTs = admin.firestore.Timestamp.fromDate(new Date(`${receivedDate}T00:00:00`));

    const doc = {
      dataNo,
      bankCode: String(bankCode),
      subdivisionCode: String(subdivisionCode),
      bankName,
      branchName,
      paymentDate,           // keep ISO string for easy filtering in client
      paymentDateTs: paymentTs,
      receivedDate,
      receivedDateTs: receivedTs,
      scrollCount: Number(scrollCount),
      amount: Number(amount),
      remarks,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      enteredBy: 'system',   // later: use req.user?.uid or email
    };

    const ref = await db.collection('cp99').add(doc);

    return res.status(201).json({
      message: 'CP-99 entry created.',
      id: ref.id,
      dataNo,
    });
  } catch (error) {
    console.error('createCP99 error:', error);
    return res.status(500).json({ message: 'Failed to create CP-99 entry.' });
  }
};

/**
 * GET /api/cp99/all
 * Optional query params in future:
 *   ?bankCode=02101&start=2025-08-01&end=2025-08-31
 */
exports.getAllCP99 = async (req, res) => {
  try {
    let q = db.collection('cp99').orderBy('createdAt', 'desc');

    // (future) filters:
    const { bankCode, start, end } = req.query || {};
    if (bankCode) {
      q = q.where('bankCode', '==', String(bankCode));
    }
    if (start || end) {
      // filter by paymentDate (string) range for now
      if (start) q = q.where('paymentDate', '>=', start);
      if (end)   q = q.where('paymentDate', '<=', end);
    }

    const snap = await q.get();
    const data = snap.docs.map((d) => ({ id: d.id, ...d.data() }));

    return res.json(data);
  } catch (error) {
    console.error('getAllCP99 error:', error);
    return res.status(500).json({ message: 'Failed to fetch CP-99 entries.' });
  }
};
