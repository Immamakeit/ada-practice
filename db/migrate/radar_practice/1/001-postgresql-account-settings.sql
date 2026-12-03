CREATE TABLE radar_user_role (
    user_id BIGINT PRIMARY KEY REFERENCES awa_user(id) ON DELETE CASCADE,
    role VARCHAR(32) NOT NULL CHECK (role IN ('admin', 'user'))
);

CREATE TABLE radar_user_settings (
    user_id BIGINT PRIMARY KEY REFERENCES awa_user(id) ON DELETE CASCADE,
    settings JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
