// Maps PostgreSQL error codes / named exceptions raised by stored procedures to HTTP
// status codes. Kept pure and dependency-free so it can be unit-tested.
export function mapPostgresErrorToStatus(code?: string): number {
  switch (code) {
    case "insufficient_privilege":
    case "42501":
      return 403;
    case "no_data_found":
      return 404;
    case "23P01": // exclusion_violation: overlapping booking
    case "23505": // unique_violation: duplicate
      return 409;
    case "check_violation":
    case "23514":
      return 422;
    default:
      return 400;
  }
}
