#!/usr/bin/env bash
# Layer-3 Validation: Smoke test Layer-2 ALB DNS for UI (/), API Health (/api/health), and Tasks (/api/tasks).
set -euo pipefail

LAYER3_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$LAYER3_DIR/config.env"

ALB_DNS="$(aws elbv2 describe-load-balancers --region "$AWS_REGION" \
  --names "$ALB_NAME" --query 'LoadBalancers[0].DNSName' --output text)"
[ -n "$ALB_DNS" ] && [ "$ALB_DNS" != "None" ] || {
  echo "ERROR: Could not find ALB $ALB_NAME in $AWS_REGION" >&2
  exit 1
}

echo "== Checking Layer-2 ALB Target Group Health =="
for tg in "$UI_TG_NAME" "$API_TG_NAME"; do
  TG_ARN="$(aws elbv2 describe-target-groups --region "$AWS_REGION" \
    --names "$tg" --query 'TargetGroups[0].TargetGroupArn' --output text 2>/dev/null || echo None)"
  if [ "$TG_ARN" != "None" ]; then
    echo "--- Target Group: $tg ---"
    aws elbv2 describe-target-health --region "$AWS_REGION" \
      --target-group-arn "$TG_ARN" \
      --query 'TargetHealthDescriptions[].[Target.Id,Target.Port,TargetHealth.State,TargetHealth.Reason]' \
      --output table
  fi
done

echo "== End-to-End Smoke Test via http://${ALB_DNS} =="
for attempt in $(seq 1 24); do
  if curl -fsS -o /dev/null "http://${ALB_DNS}/" && \
     curl -fsS "http://${ALB_DNS}/api/health" >/dev/null 2>&1; then
    echo "UI OK        -> http://${ALB_DNS}/"
    echo -n "API Health   -> "
    curl -fsS "http://${ALB_DNS}/api/health"
    echo
    echo -n "API /tasks   -> "
    curl -fsS "http://${ALB_DNS}/api/tasks"
    echo
    echo "=========================================================="
    echo "Job Portal Layer-3 Deployment is LIVE at: http://${ALB_DNS}/"
    echo "=========================================================="
    exit 0
  fi
  echo "Waiting for ALB targets to become healthy (attempt ${attempt}/24)..."
  sleep 10
done

echo "ERROR: End-to-end smoke test failed against http://${ALB_DNS}" >&2
exit 1
