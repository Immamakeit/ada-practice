CREATE TABLE radar_track_observation (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    icao24 CHAR(6) NOT NULL CHECK (char_length(icao24) = 6),
    callsign VARCHAR(8) NOT NULL DEFAULT '',
    origin_country VARCHAR(128) NOT NULL DEFAULT '',
    observed_at TIMESTAMPTZ,
    last_contact_at TIMESTAMPTZ NOT NULL,
    longitude DOUBLE PRECISION,
    latitude DOUBLE PRECISION,
    baro_altitude DOUBLE PRECISION,
    on_ground BOOLEAN NOT NULL,
    velocity DOUBLE PRECISION CHECK (velocity IS NULL OR velocity >= 0),
    true_track DOUBLE PRECISION CHECK (true_track IS NULL OR true_track >= 0 AND true_track < 360),
    vertical_rate DOUBLE PRECISION,
    geo_altitude DOUBLE PRECISION,
    squawk VARCHAR(8) NOT NULL DEFAULT '',
    spi BOOLEAN NOT NULL,
    position_source INTEGER CHECK (position_source IS NULL OR position_source BETWEEN 0 AND 3),
    category INTEGER CHECK (category IS NULL OR category BETWEEN 0 AND 20),
    collected_at TIMESTAMPTZ NOT NULL,
    CHECK ((longitude IS NULL) = (latitude IS NULL)),
    CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
    CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    UNIQUE (icao24, last_contact_at)
);

CREATE INDEX radar_track_observation_replay_idx
    ON radar_track_observation (icao24, observed_at, collected_at);
CREATE INDEX radar_track_observation_collected_idx
    ON radar_track_observation (collected_at, id);
