import { assertEquals } from "jsr:@std/assert@1";
import { mapPostgresErrorToStatus } from "./errors.ts";

Deno.test("maps privilege errors to 403", () => {
  assertEquals(mapPostgresErrorToStatus("insufficient_privilege"), 403);
  assertEquals(mapPostgresErrorToStatus("42501"), 403);
});

Deno.test("maps overlap/duplicate to 409", () => {
  assertEquals(mapPostgresErrorToStatus("23P01"), 409);
  assertEquals(mapPostgresErrorToStatus("23505"), 409);
});

Deno.test("maps check violations to 422", () => {
  assertEquals(mapPostgresErrorToStatus("check_violation"), 422);
  assertEquals(mapPostgresErrorToStatus("23514"), 422);
});

Deno.test("maps not-found to 404 and unknown to 400", () => {
  assertEquals(mapPostgresErrorToStatus("no_data_found"), 404);
  assertEquals(mapPostgresErrorToStatus(undefined), 400);
  assertEquals(mapPostgresErrorToStatus("99999"), 400);
});
