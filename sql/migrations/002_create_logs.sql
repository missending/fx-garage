CREATE TABLE IF NOT EXISTS fx_garage_logs (
    id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    owner VARCHAR(64) NOT NULL,
    plate VARCHAR(8) NOT NULL,
    action VARCHAR(32) NOT NULL,
    actor VARCHAR(64) NOT NULL,
    details JSON NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_fx_garage_logs_owner (owner),
    KEY idx_fx_garage_logs_plate (plate),
    KEY idx_fx_garage_logs_created (created_at)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;
