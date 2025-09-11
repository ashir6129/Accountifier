// models/remittanceModel.js
const BaseModel = require('./baseModel');

class Remittance extends BaseModel {
  constructor() {
    super('remittance');
  }
}

module.exports = Remittance;