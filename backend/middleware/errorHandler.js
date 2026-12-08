const errorHandler = (err, req, res, next) => {
  const parseError = err && err.type === 'entity.parse.failed';
  if (!parseError) console.error(err && err.stack ? err.stack : err);
  const status = parseError ? 400 : (err && err.status) || 500;
  const message = parseError ? 'Invalid request body' : (err && err.message) || 'Internal Server Error';
  res.status(status).json({ error: message });
};

module.exports = errorHandler;