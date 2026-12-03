CREATE TABLE radar_retention_run (
    id SMALLINT PRIMARY KEY CHECK (id = 1),
    completed_at TIMESTAMPTZ NOT NULL,
    max_age_days BIGINT NOT NULL CHECK (max_age_days > 0),
    max_storage_bytes BIGINT NOT NULL CHECK (max_storage_bytes > 0),
    used_before_bytes BIGINT NOT NULL CHECK (used_before_bytes >= 0),
    used_after_bytes BIGINT NOT NULL CHECK (used_after_bytes >= 0),
    deleted_rows BIGINT NOT NULL CHECK (deleted_rows >= 0),
    result_status VARCHAR(16) NOT NULL CHECK (result_status IN ('completed', 'failed'))
);
