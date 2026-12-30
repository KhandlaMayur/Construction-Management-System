const jwt = require('jsonwebtoken');

function requireAuth(req, res, next) {
  const authorization = req.get('authorization') || '';
  const match = authorization.match(/^Bearer\s+(.+)$/i);
  if (!match) {
    return res.status(401).json({ message: 'Sign in to continue.' });
  }

  try {
    const claims = jwt.verify(match[1], process.env.JWT_SECRET);
    req.user = { id: Number(claims.sub), name: claims.name };
    return next();
  } catch {
    return res.status(401).json({ message: 'Your session has expired. Sign in again.' });
  }
}

module.exports = requireAuth;
