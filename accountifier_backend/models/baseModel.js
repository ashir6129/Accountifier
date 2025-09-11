// models/baseModel.js
const db = require('../config/firebase');

class BaseModel {
  constructor(collectionName) {
    if (!collectionName) {
      throw new Error('Collection name is required for BaseModel.');
    }
    this.collection = db.collection(collectionName);
  }

  async create(data) {
    const docRef = this.collection.doc();
    await docRef.set(data);
    return { id: docRef.id, ...data };
  }

  async findAll() {
    const snapshot = await this.collection.get();
    const results = [];
    snapshot.forEach(doc => results.push({ id: doc.id, ...doc.data() }));
    return results;
  }

  async exists(queryField, queryValue) {
    const snapshot = await this.collection.where(queryField, '==', queryValue).get();
    return !snapshot.empty;
  }
}

module.exports = BaseModel;