# TFLint for every stack under infra/. Run from the repository root:
#   tflint --init --config "$PWD/infra/.tflint.hcl"
#   tflint --recursive --config "$PWD/infra/.tflint.hcl" --chdir infra
config {
  call_module_type = "local"
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "azurerm" {
  enabled = true
  version = "0.33.0"
  source  = "github.com/terraform-linters/tflint-ruleset-azurerm"
}
