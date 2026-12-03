CREATE TABLE radar_retention_config (
    id SMALLINT PRIMARY KEY CHECK (id = 1),
    max_age_days BIGINT NOT NULL CHECK (max_age_days > 0),
    max_storage_bytes BIGINT NOT NULL CHECK (max_storage_bytes > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
