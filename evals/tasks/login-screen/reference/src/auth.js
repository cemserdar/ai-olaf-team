const crypto = require('crypto');

function hashPassword(password) {
  return new Promise((resolve, reject) => {
    const salt = crypto.randomBytes(16).toString('hex');
    crypto.scrypt(String(password), salt, 32, (err, key) => err ? reject(err) : resolve(salt + ':' + key.toString('hex')));
  });
}
function verifyPassword(password, hash) {
  return new Promise((resolve, reject) => {
    const [salt, hex] = String(hash).split(':');
    if (!salt || !hex) return resolve(false);
    crypto.scrypt(String(password), salt, 32, (err, key) => {
      if (err) return reject(err);
      const want = Buffer.from(hex, 'hex');
      resolve(want.length === key.length && crypto.timingSafeEqual(want, key));
    });
  });
}
class Sessions {
  constructor() { this.tokens = new Map(); }
  create(username) { const t = crypto.randomBytes(24).toString('hex'); this.tokens.set(t, username); return t; }
  user(header) {
    const m = /^Bearer (\S+)$/.exec(header || '');
    return m ? this.tokens.get(m[1]) || null : null;
  }
}
module.exports = { hashPassword, verifyPassword, Sessions };
