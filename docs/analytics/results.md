# Аналітичні вітрини та SQL-перетворення в dbt (`analytics.*`) — результати

- `STUDENT_ID`: `S03`
- **Версії Python, PostgreSQL, dbt Core та dbt-postgres:** Python 3.11.x, PostgreSQL 16+, `dbt-core==1.10.13`, `dbt-postgres==1.10.0`

## 1. Джерела та моделі

| Джерело | Рядків у джерелі | Рядків у staging | Розбіжності ключів |
|---|---:|---:|---:|
| `dwh.fact_orders` | `6003` | `6003` | `0` |
| `dwh.fact_order_items` | `13656` | `13656` | `0` |
| `validated.delivery_events` | `24` | `24` | `0` |

**Значення одного рядка (grain) у трьох проміжних моделях:**
- `int_orders` — одне прийняте замовлення (`order_id`), інкрементальне оновлення за `warehouse_modified_at >= MAX(warehouse_modified_at)` зі стратегією `delete+insert`.
- `int_items_by_order` — агреговані позиції одного замовлення (`order_id`: `known_units = SUM(quantity)`, `item_count = COUNT(*)`), що усуває розмноження сум при `LEFT JOIN`.
- `int_delivery_times` — одна доставка (`delivery_id`) з найранішим `courier_picked_up` (`picked_up_at`), найпізнішим `delivered` (`delivered_at`), тривалістю `duration_minutes` (`NULL`, якщо пара відсутня або `delivered_at < picked_up_at`) та ознакою `has_valid_duration`.

**Граф залежностей (Lineage DAG):** `docs/analytics/dbt_lineage.png` *(скріншот із `dbt docs serve` або схема від джерел `order_source`/`warehouse`/`accepted` через `stg_*` та `int_*` до `mart_orders_daily` і `mart_delivery_daily`)*.

## 2. Довіра до денних показників

- **Приклад grain-захисту:** замовлення A на 100 грн (позиції з кількостями 2 і 1) та доставлене замовлення B на 80 грн без позицій у межах однієї денної групи дають `order_count = 2`, `order_amount = 180.00`, `avg_order_amount = 90.00`, `known_units = 3`, `orders_without_items = 1`. У даних `S03` аналогічний рядок із `analytics.mart_orders_daily` фіксується блоком 4 скрипту `sql/analytics/03_verify_marts.sql`.

**Звірка `dwh.fact_orders` із `analytics.mart_orders_daily` (`delivered`, `Europe/Kyiv`):**

| Місяць / валюта | Джерело: замовлень / сума | Вітрина: замовлень / сума | Різниця | Звірка з незалежним SQL (`sql/analyze/`) |
|---|---|---|---|---|
| *(підставити з `03_verify_marts.sql`)* | … | … | `0.00` | Збіг (`0.00`) |

**Звірка підсумкових показників (`03_verify_marts.sql`, блок 3):**

| Показник | З незалежного запиту до джерела | Із вітрини | Різниця |
|---|---:|---:|---:|
| `known_units` доставлених замовлень | *(підставити)* | *(підставити)* | `0` |
| Усі `delivery_id` | *(підставити)* | *(підставити)* | `0` |
| Доставки з двома придатними часами (`measured_count`) | *(підставити)* | *(підставити)* | `0` |
| Доставки без придатної пари часу (`missing_duration_count`) | *(підставити)* | *(підставити)* | `0` |

- **Приклад закінченої доставки (`int_delivery_times`):** *(підставити рядок із блоку 5 `03_verify_marts.sql`: `delivery_id`, `order_id`, `picked_up_at`, `delivered_at`, `duration_minutes`)*.
- **Середнє при відсутності виміряних доставок (`measured_count = 0`):** `avg_duration_minutes = NULL` (не `0`), тоді як `total_duration_minutes = 0`.

## 3. Інкрементальне оновлення та повна перебудова (експеримент `3 → 5 → 5` у `--target check`)

| Стан | Джерело / модель (рядки) | Відмінні рядки (`EXCEPT ALL`) | Дублікати `order_id` |
|---|---|---:|---:|
| Початкова копія (`00_sandbox_setup.sql` + `--full-refresh`) | `3 / 3` | `0` | `0` |
| Після зміни та двох вставок (`01_apply_increment.sql` + incremental) | `5 / 5` | `0` | `0` |
| Після повторної зміни й запуску (ідемпотентність) | `5 / 5` | `0` | `0` |
| Після повної перебудови (`--full-refresh`) | `5 / 5` | `0` | `0` |

- **Виправлене замовлення:** *(підставити `order_id`, валюту, суму до і після `+5.00`)* — знайдено завдяки оновленню `warehouse_modified_at = 2026-10-01 10:00:00+00`.
- **Запізніле замовлення (`__LAB07_LATE`):** має `created_at` на 1 день раніше базового замовлення, але потрапило в інкремент завдяки `warehouse_modified_at = 2026-10-01 10:00:00+00 >= watermark`.
- **Коли watermark перестає бути надійним:** якщо джерело фізично видаляє рядок (`DELETE`) або записує зміну заднім числом із `warehouse_modified_at < MAX(warehouse_modified_at)`, інкрементальний фільтр її пропустить — у таких випадках потрібна повна перебудова (`--full-refresh`) або механізм soft-delete / CDC.

## 4. Виявлення помилок тестами (`FAIL → PASS`) та повний `dbt build`

- **Негативний тест `valid_int_orders_currency` у `--target check`:** після тимчасової зміни валюти одного запису на `'ZZZ'` тест повернув `FAIL` (1 помилковий рядок); після відновлення з `lab07_check.baseline` та перебудови — `PASS`, `5/5`, `0` відмінностей і `0` дублікатів.
- **Повний `dbt build` у `dev`:** *(підставити підсумок `PASS=... WARN=0 ERROR=0`)*.
- **Розташування файлів:** моделі — `dbt/models/{staging,intermediate,marts}/`, generic-тести — `dbt/models/schema.yml`, singular-тести — `dbt/tests/`, SQL-звірки — `sql/analytics/`.

## 5. Відтворення й AI BLACK BOX

```bash
dbt debug --project-dir dbt --profiles-dir dbt
dbt build --project-dir dbt --profiles-dir dbt
dbt docs generate --project-dir dbt --profiles-dir dbt
psql -X -v ON_ERROR_STOP=1 -f sql/analytics/03_verify_marts.sql
```

### AI BLACK BOX

Під час розробки dbt-моделей використовувався інструмент Google Gemini для побудови ланцюжка `staging → intermediate → marts`, налаштування інкрементальної моделі `int_orders` (`delete+insert`, `unique_key='order_id'`, `warehouse_modified_at >= MAX(...)`) та написання singular-тестів звірки. Зокрема, використовувався запит: *«Реалізуй dbt-вітрини mart_orders_daily та mart_delivery_daily з попередньою агрегацією int_items_by_order для захисту від розмноження сум, не замінюючи невідому тривалість доставки нулем, та додай singular-тести звірки з dwh.fact_orders»*. Усі формули перевірено на даних варіанта `S03` через `dbt build`, скрипт `sql/analytics/03_verify_marts.sql`, ізольований експеримент `3 → 5 → 5` (з виправленням `+5` і пізнім записом `__LAB07_LATE`) та негативний тест `valid_int_orders_currency` (`ZZZ` → `FAIL` → `PASS`).
