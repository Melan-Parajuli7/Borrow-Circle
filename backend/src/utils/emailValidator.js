require('dotenv').config();

// Default to the two college domains when the env var is unset (e.g. in tests
// that require services before calling dotenv.config()).
const ALLOWED_DOMAINS = (process.env.ALLOWED_EMAIL_DOMAINS
  || "patancollege.edu.np,study.beds.ac.uk")
  .split(',')
  .map((d) => d.trim().toLowerCase())
  .filter(Boolean);

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Lowercases, trims, and fixes the common "comma instead of dot" typo in the
// domain (e.g. "user@college.edu,np" -> "user@college.edu.np").
const normalizeEmail = (email) =>
  String(email || '')
    .trim()
    .toLowerCase()
    .replace(/,/g, ".");

const isValidEmailFormat = (email) => EMAIL_REGEX.test(email);

// compares the exact domain, so "x@fakepatancollege.edu.np" is rejected
const isAllowedDomain = (email) => {
  const domain = email.split('@')[1];
  return ALLOWED_DOMAINS.includes(domain);
};

module.exports = { normalizeEmail, isValidEmailFormat, isAllowedDomain, ALLOWED_DOMAINS };