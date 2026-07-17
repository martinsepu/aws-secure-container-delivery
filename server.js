const express = require('express');
const app = express();
const PORT = 3000;

app.get('/', (req, res) => {
  res.send({ status: "success", message: "Hello Lab3 Interviewers!" });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Server running on port ${PORT}`);
});