# Аналітичні вітрини та SQL-перетворення в dbt (`analytics.*`) — результати

- `STUDENT_ID`: `S03`
- **Гілка / PR / tag:** `feat/dbt-marts` · Pull Request `#7` (`+888 -5`, `29 files changed`) · Tag `lab-07-v1` (`480d841`)
- **Версії Python, PostgreSQL, dbt Core та dbt-postgres:** Python `3.11.18` (`macOS-15.8.1-arm64`), PostgreSQL `16+`, `dbt-core==1.10.13`, `dbt-postgres==1.10.0`

## 1. Джерела та моделі

| Джерело | Рядків у джерелі | Рядків у staging | Розбіжності ключів (`EXCEPT ALL`) |
|---|---:|---:|---:|
| `dwh.fact_orders` → `analytics.stg_orders` | `6003` | `6003` | `0` |
| `dwh.fact_order_items` → `analytics.stg_items` | `13656` | `13656` | `0` |
| `validated.delivery_events` → `analytics.stg_events` | `24` | `24` | `0` |

**Значення одного рядка (grain) у трьох проміжних моделях:**
- `int_orders` — одне прийняте замовлення (`order_id`), матеріалізація `incremental` (`unique_key='order_id'`, `incremental_strategy='delete+insert'`, фільтр `warehouse_modified_at >= MAX(warehouse_modified_at)`).
- `int_items_by_order` — попередньо агреговані позиції одного замовлення (`order_id`: `known_units = SUM(quantity)`, `item_count = COUNT(*)`), що виключає розмноження сум замовлень при `LEFT JOIN`.
- `int_delivery_times` — одна доставка (`delivery_id`) із `picked_up_at = MIN(occurred_at)` для `courier_picked_up`, `delivered_at = MAX(occurred_at)` для `delivered`, `duration_minutes = EXTRACT(EPOCH FROM (delivered_at - picked_up_at)) / 60.0` (`NULL`, якщо пари немає або `delivered_at < picked_up_at`) та `has_valid_duration`.

**Граф залежностей (Lineage DAG):** `docs/analytics/dbt_lineage.png`.

## 2. Довіра до денних показників

- **Приклад захисту зерна (grain) у даних `S03`:** на `2026-09-01` (`UAH`) у `analytics.mart_orders_daily` присутні доставлені API-замовлення без прийнятих позицій (наприклад, `Market Foods 10`: `order_count = 1`, `order_amount = 368.97`, `avg_order_amount = 368.97`, `known_units = 0`, `orders_without_items = 1`; `Urban Place 12`: `order_count = 1`, `order_amount = 1337.61`, `known_units = 0`, `orders_without_items = 1`). Усі такі замовлення збережено без створення фіктивних позицій із `quantity = 0`.

**Звірка `dwh.fact_orders` із `analytics.mart_orders_daily` (`order_status = 'delivered'`, `Europe/Kyiv`):**

| Місяць / валюта | Джерело: замовлень / сума | Вітрина: замовлень / сума | Різниця | Звірка з незалежним SQL (`sql/analyze/`) |
|---|---:|---:|---:|---|
| `2026-09` / `UAH` | `9` / `4073.54` | `9` / `4073.54` | `0.00` | Збіг (`0.00`) |
| `2026-08` / `EUR` | `1` / `19.46` | `1` / `19.46` | `0.00` | Збіг (`0.00`) |
| `2026-08` / `UAH` | `416` / `216039.77` | `416` / `216039.77` | `0.00` | Збіг (`0.00`) |
| `2026-08` / `USD` | `3` / `28.90` | `3` / `28.90` | `0.00` | Збіг (`0.00`) |
| `2026-07` / `EUR` | `6` / `54.81` | `6` / `54.81` | `0.00` | Збіг (`0.00`) |
| `2026-07` / `UAH` | `410` / `218584.14` | `410` / `218584.14` | `0.00` | Збіг (`0.00`) |
| `2026-07` / `USD` | `6` / `62.47` | `6` / `62.47` | `0.00` | Збіг (`0.00`) |
| `2026-06` / `UAH` | `398` / `203947.86` | `398` / `203947.86` | `0.00` | Збіг (`0.00`) |
| `2026-05` / `UAH` | `405` / `221635.55` | `405` / `221635.55` | `0.00` | Збіг (`0.00`) |
| `2026-04` / `UAH` | `391` / `212198.90` | `391` / `212198.90` | `0.00` | Збіг (`0.00`) |

**Звірка підсумкових показників (`sql/analytics/03_verify_marts.sql`):**

| Показник | З незалежного запиту до джерела | Із вітрини | Різниця |
|---|---:|---:|---:|
| `known_units` доставлених замовлень | `13887` | `13887` | `0` |
| Усі `delivery_id` | `8` | `8` | `0` |
| Доставки з двома придатними часами (`measured_count`) | `8` | `8` | `0` |
| Доставки без придатної пари часу (`missing_duration_count`) | `0` | `0` | `0` |

- **Приклад закінченої доставки (`analytics.int_delivery_times`):** `S03-D0006001` (`order_id = S03-O0006001`): `picked_up_at = 2026-09-01 11:35:04+03`, `delivered_at = 2026-09-01 12:03:04+03`, `duration_minutes = 28.00`, `has_valid_duration = true`. Невиміряних доставок у поточному зрізі `S03` — `0`.
- **Середнє при відсутності виміряних доставок (`measured_count = 0`):** `avg_duration_minutes = NULL` (не `0`), тоді як `total_duration_minutes = 0`.

## 3. Інкрементальне оновлення та повна перебудова (експеримент `3 → 5 → 5` у `--target check`)

| Стан | Джерело / модель (рядки) | Відмінні рядки (`EXCEPT ALL`) | Дублікати `order_id` |
|---|---|---:|---:|
| Початкова копія (`00_sandbox_setup.sql` + `--full-refresh`) | `3 / 3` | `0` | `0` |
| Після зміни та двох вставок (`01_apply_increment.sql` + incremental `INSERT 0 5`) | `5 / 5` | `0` | `0` |
| Після повторної зміни й запуску (incremental `INSERT 0 3`) | `5 / 5` | `0` | `0` |
| Після повної перебудови (`--full-refresh`, `SELECT 5`) | `5 / 5` | `0` | `0` |

- **Виправлене замовлення:** `S03-O0000001` (`UAH`), `total_amount` зросла з `353.65` до `358.65` (`+5.00`), `warehouse_modified_at` оновився з `2026-09-08 11:00:00+03` до `2026-10-01 13:00:00+03`.
- **Запізніле замовлення:** `S03-O0000001__LAB07_LATE` (`353.65 UAH`), `created_at = 2025-08-31 13:20:42+03` (на 1 день раніше базового замовлення), `warehouse_modified_at = 2026-10-01 13:00:00+03`. Його знайдено, бо фільтр інкременту орієнтується на `warehouse_modified_at >= watermark`, а не на `created_at`. Також вставлено нове замовлення `S03-O0000001__LAB07_NEW` (`created_at = 2025-09-02 13:20:42+03`).
- **Обмеження watermark:** якщо джерело фізично видаляє рядок (`DELETE`) або записує правку заднім числом із `warehouse_modified_at < MAX(warehouse_modified_at)`, інкрементальний фільтр її пропустить — тоді потрібна повна перебудова (`--full-refresh`) або політика soft-delete / CDC.

## 4. Виявлення помилок тестами (`FAIL → PASS`) та повний `dbt build`

- **Негативний тест `valid_int_orders_currency` у `--target check`:** після тимчасової зміни валюти `min(order_id)` на `'ZZZ'` та перебудови тест повернув `FAIL 1` (`Got 1 result, configured to fail if != 0`); після відновлення валюти з `lab07_check.baseline` — `PASS`, `5/5`, `0` відмінностей і `0` дублікатів.
- **Повний `dbt build` у `dev`:** `Finished running 1 incremental model, 2 table models, 55 data tests, 5 view models in 1.10s. Done. PASS=63 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=63`.
- **Розташування файлів:** моделі — `dbt/models/{staging,intermediate,marts}/`, generic-тести — `dbt/models/schema.yml`, singular-тести — `dbt/tests/`, SQL-звірки — `sql/analytics/`, граф залежностей — `docs/analytics/dbt_lineage.png`.

## 5. Відтворення й AI BLACK BOX

```bash
dbt debug --project-dir dbt --profiles-dir dbt
dbt build --project-dir dbt --profiles-dir dbt
dbt docs generate --project-dir dbt --profiles-dir dbt
psql -X -v ON_ERROR_STOP=1 -f sql/analytics/03_verify_marts.sql
```

### AI BLACK BOX

Під час розробки dbt-проєкту використовувався інструмент Google Gemini для побудови ланцюжка моделей `staging → intermediate → marts`, налаштування інкрементальної моделі `int_orders` (`delete+insert`, `unique_key='order_id'`, `warehouse_modified_at >= MAX(...)`) та створення generic- і singular-тестів (`schema.yml`, `dbt/tests/`). Зокрема, використовувався запит: *«Реалізуй dbt-вітрини mart_orders_daily та mart_delivery_daily з попередньою агрегацією int_items_by_order для захисту від розмноження сум, не замінюючи невідому тривалість доставки нулем, та додай singular-тести звірки з dwh.fact_orders»*. Усі формули перевірено на даних варіанта `S03` через `dbt build` (`PASS=63 WARN=0 ERROR=0`), звірку `sql/analytics/03_verify_marts.sql`, ізольований експеримент `3 → 5 → 5` (виправлення `S03-O0000001` на `+5.00` і пізній запис `__LAB07_LATE`) та негативний тест `valid_int_orders_currency` (`ZZZ` → `FAIL 1` → `PASS`).

- **Що передається далі:** повний робочий `dbt/` у корені репозиторію з `profiles.yml.example`, а також узгоджені схеми `dwh`, `validated` та `analytics` (`mart_orders_daily`, `mart_delivery_daily`).
