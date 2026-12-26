-- One line for each answer, kept for a few weeks (worker.js), and the sums of each week, kept for good.
CREATE TABLE records (
    day TEXT NOT NULL, sula TEXT NOT NULL, hyprland TEXT NOT NULL, quickshell TEXT NOT NULL, distribution TEXT NOT NULL,
    graphics TEXT NOT NULL, laptop TEXT NOT NULL, screens TEXT NOT NULL, crashes TEXT NOT NULL
);
CREATE TABLE weeks (week TEXT PRIMARY KEY, computers INTEGER NOT NULL);
CREATE TABLE sums (week TEXT NOT NULL, field TEXT NOT NULL, value TEXT NOT NULL, computers INTEGER NOT NULL, PRIMARY KEY (week, field, value));
