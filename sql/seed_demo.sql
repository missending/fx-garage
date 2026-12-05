SET @owner = 'license:replace-with-your-identifier';

INSERT INTO fx_garage_vehicles (owner, plate, model, type, nickname, garage, state, props)
VALUES
    (@owner, 'FXG 0001', 'sultan', 'car', 'Daily', 'legion', 'stored', '{"plate":"FXG 0001"}'),
    (@owner, 'FXG 0002', 'bati', 'motorcycle', NULL, 'legion', 'stored', '{"plate":"FXG 0002"}'),
    (@owner, 'FXG 0003', 'kuruma', 'car', 'Armored', 'pillbox', 'stored', '{"plate":"FXG 0003"}'),
    (@owner, 'FXG 0004', 'blista', 'car', NULL, 'impound', 'impounded', '{"plate":"FXG 0004"}');

UPDATE fx_garage_vehicles SET impound_reason = 'Abandoned on the highway' WHERE plate = 'FXG 0004';
