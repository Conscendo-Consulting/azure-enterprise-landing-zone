variables {
  subscription_id = "11111111-1111-1111-1111-111111111111"
  team_group_id   = "22222222-2222-2222-2222-222222222222"
  network         = "10.24.8.0/24"
}
run "claims" {
  command = plan
  assert {
    condition     = output.baseline.subnet == "10.24.8.0/26" && output.baseline.name == "claims-sandbox" && output.baseline.tags.environment == "sandbox"
    error_message = "Unexpected sandbox allocation."
  }
}
run "reject_network_10_24_8_3_24" {
  command = plan
  variables { network = "10.24.8.3/24" }
  expect_failures = [var.network]
}
run "reject_network_10_0_0_0_16" {
  command = plan
  variables { network = "10.0.0.0/16" }
  expect_failures = [var.network]
}
run "reject_network_192_168_0_0_24" {
  command = plan
  variables { network = "192.168.0.0/24" }
  expect_failures = [var.network]
}
run "reject_network_invalid" {
  command = plan
  variables { network = "invalid" }
  expect_failures = [var.network]
}
run "reject_workload_Prod_01" {
  command = plan
  variables { workload = "Prod-01" }
  expect_failures = [var.workload]
}
run "reject_subscription_id_wrong" {
  command = plan
  variables { subscription_id = "wrong" }
  expect_failures = [var.subscription_id]
}
run "reject_team_group_id_wrong" {
  command = plan
  variables { team_group_id = "wrong" }
  expect_failures = [var.team_group_id]
}
