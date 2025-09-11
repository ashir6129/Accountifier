// utils/validator.js

const validator = {
  validateCP99: (data) => {
    if (!data.date || !data.totalAmount) {
      return 'Missing required fields: date or totalAmount';
    }
    // Add more validation rules here
    return null; // Return null if validation passes
  },

  validateCP100: (data) => {
    if (!data.date || !data.totalAmount) {
      return 'Missing required fields: date or totalAmount';
    }
    // Add more validation rules here
    return null;
  },
  
  // You can add more validator functions here
};

module.exports = validator;