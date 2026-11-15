ALTER TABLE jobs ADD COLUMN request_key TEXT;
CREATE UNIQUE INDEX job_create_request ON jobs(author,request_key) WHERE request_key IS NOT NULL;
INSERT INTO schema_versions VALUES (2);
