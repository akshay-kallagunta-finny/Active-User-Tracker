WITH bounds AS (
  SELECT 
    CURRENT_DATE::date AS end_date,
    '2025-08-16'::date AS start_date
),
base AS (
  SELECT
    ud.user_id,
    u.mobile_number,
    LOWER(ud.platform_type) AS platform,
    TO_TIMESTAMP(ud.last_login_at) AS login_time,
    DATE(TO_TIMESTAMP(ud.last_login_at)) AS login_date
  FROM user_device ud
  JOIN finny_user u ON ud.user_id = u.id
  JOIN bounds b ON TRUE
  WHERE TO_TIMESTAMP(ud.last_login_at) >= b.start_date
    AND TO_TIMESTAMP(ud.last_login_at) <  (b.end_date + INTERVAL '1 day')
	AND u.status = 'ACTIVE'
    AND u.mobile_number NOT IN (
      'Id2zL44Xg7EzkXUgl09jjA==','DuviEuzu6FIrlIOYO9sK/g==','zJCmL6/3v89YPNjGC4U/Ww==',
      'GmnOMpVSM7TEWQZg8t1YIA==','wn7IakrMnyo+MSqtKCMp2Q==','otyt6E2EBtwfLjVB3pMofw==',
      'MAjKu0PF3DQxdTkuDxnZ2w==','xLHMOd4X9PugdYNMT6nDIw==','QkOgudA8imv5rmjqnYUbYQ=='
    )
    AND DATE(TO_TIMESTAMP(u.created_at)) <> DATE(TO_TIMESTAMP(ud.last_login_at))
),
per_user_day_platform AS (
  SELECT
    user_id,
    mobile_number,
    platform,
    login_date,
    login_time,
    ROW_NUMBER() OVER (
      PARTITION BY user_id, login_date, platform
      ORDER BY login_time DESC
    ) AS rn
  FROM base
),
user_platform_usage AS (
  SELECT
    user_id,
    MAX(CASE WHEN platform = 'android' THEN 1 ELSE 0 END) AS has_android,
    MAX(CASE WHEN platform = 'ios' THEN 1 ELSE 0 END) AS has_ios
  FROM per_user_day_platform
  WHERE rn = 1
  GROUP BY user_id
),
latest_login AS (
  SELECT 
    user_id,
    platform,
    login_time,
    mobile_number
  FROM (
    SELECT
      user_id,
      platform,
      login_time,
      mobile_number,
      ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_time DESC) AS rn
    FROM per_user_day_platform
    WHERE rn = 1
  ) ranked
  WHERE rn = 1
),
final_users AS (
  SELECT
    up.user_id,
    ll.mobile_number,
    ll.login_time AS last_login_time,
    ll.platform,
    CASE 
      WHEN up.has_android = 1 AND up.has_ios = 0 THEN 'android_only'
      WHEN up.has_android = 0 AND up.has_ios = 1 THEN 'ios_only'
      WHEN up.has_android = 1 AND up.has_ios = 1 THEN 'both_android_ios'
    END AS user_category
  FROM user_platform_usage up
  JOIN latest_login ll ON ll.user_id = up.user_id
)
SELECT
  user_id,
  mobile_number,
  last_login_time,
  platform AS last_login_platform
FROM final_users
WHERE user_category = 'both_android_ios'
ORDER BY last_login_time DESC;