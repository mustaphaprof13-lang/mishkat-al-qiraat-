-- Permit authenticated policy expressions to invoke the narrowly scoped helper.
-- The private schema remains unavailable to anon and the Data API.
GRANT USAGE ON SCHEMA private TO authenticated;
