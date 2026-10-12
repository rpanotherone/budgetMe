-- Emails are looked up case-insensitively (UserRepository.findByEmailIgnoreCase) and normalized to lower case
-- by the service; enforce case-insensitive uniqueness in the DB too. uq_users_email is kept (harmless, exact match).
-- Fails if existing rows differ only by case: merge/delete those users first.
CREATE UNIQUE INDEX uq_users_email_lower ON users (lower(email));
