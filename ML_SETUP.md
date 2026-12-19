# Forecast methodology

The shipped snapshot contains 357 historical [PSL matches](https://cricsheet.org/downloads/psl_json.zip), 460 listed players, February 2016 to May 2026. Cricsheet, Open Data Commons Attribution 1.0. The archive used here had SHA-256 59222DD5BEC34D7A1D4510F49BBFAD3A98BED21582865AFE061C91DEFEEABEF0. Upstream files may change.

## Reproduce

Use Python 3.11+ from the project root. The model itself needs only the standard library. Validate before rebuilding. These commands replace the bundled artifacts.

```powershell
python tools/dataset.py .\psl_json.zip
python tools/bundle.py .\psl_json.zip
python ml/train_model.py .\psl_json.zip
python -m unittest discover -s tools -v
flutter pub get
flutter test
```

The pipeline identifies batters by registry ID and format, sums batter runs across regular innings for each striker and omits matches without a striker appearance. Each training row uses the previous five such appearances. Matches on one date are featurized before that date updates history. An ordinary least squares line estimates next-match runs from the previous-five mean. The baseline is the training target mean. Prediction floors negative estimates at zero.

The first 80% of eligible dates formed the training period. The holdout started 2025-04-20. Training used 3,209 examples. The later 836 predictions use only earlier observed scores as history, including earlier holdout dates. Coefficients never see holdout targets. MAE was 16.26 runs, RMSE 21.08 and baseline MAE 17.17. The mean absolute improvement was 0.91 runs. The model is educational and has considerable individual error.

The shipped slope is 0.43645, with intercept 11.71738. Current features in assets/models/forecast.json include the latest observed results through 2026-05-03. Forecasts always use this frozen snapshot. The what-if slider changes only recent form. Opponent, venue, batting order, selection bias, pitch and injury are unmodeled. Training on another competition requires updating the source labels and fixtures.
