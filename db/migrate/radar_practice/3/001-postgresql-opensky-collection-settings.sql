CREATE TABLE radar_collection_config (
    id SMALLINT PRIMARY KEY CHECK (id = 1),
    min_latitude DOUBLE PRECISION NOT NULL CHECK (min_latitude BETWEEN -90 AND 90),
    max_latitude DOUBLE PRECISION NOT NULL CHECK (max_latitude BETWEEN -90 AND 90),
    min_longitude DOUBLE PRECISION NOT NULL CHECK (min_longitude BETWEEN -180 AND 180),
    max_longitude DOUBLE PRECISION NOT NULL CHECK (max_longitude BETWEEN -180 AND 180),
    poll_seconds INTEGER NOT NULL CHECK (poll_seconds BETWEEN 10 AND 3600),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (min_latitude < max_latitude),
    CHECK (min_longitude < max_longitude)
);
