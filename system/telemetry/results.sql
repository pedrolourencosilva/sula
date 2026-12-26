-- The last four weeks that ended, by field.
SELECT week, field, value, computers FROM sums WHERE week >= date('now', '-35 days') ORDER BY week DESC, field, computers DESC;
