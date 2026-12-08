# Flask API SLOs

## Availability SLI
### The percentage of successful requests over the last 5m

Percentage of requests returning 2xx in the last hour. The availability target is 99%. 

```promql
100 *
(
  sum(increase(flask_http_request_total{job="ec2", status=~"2.."}[5m]))
  or vector(0)
)
/
sum(increase(flask_http_request_total{job="ec2"}[5m]))

```

## Error Budget - Remaining Error Budget
### The error budget is 20%

The error budget allows up to 20% of requests to fail. This panel shows the percentage of that budget remaining over the last 5 minutes. A value of 100% means the budget is unused, 0% means it is exhausted, and a negative value means the failure rate exceeded the allowance.

```promql
100 * (
  1 -
  (
    1 -
    (
      (
        sum(increase(flask_http_request_total{job="ec2", status=~"2.."}[5m]))
        or vector(0)
      )
      /
      sum(increase(flask_http_request_total{job="ec2"}[5m]))
    )
  ) / 0.20
)
```

## Throughput
### Successful requests per second

Rate of 2xx responses across all Flask instances. Use a Time series with a Range query.

```promql
sum(rate(flask_http_request_total{job="ec2",status=~"2.."}[$__rate_interval]))
```

## Latency SLI
### 90% of requests finish in these times

Estimated 90th percentile response time across all Flask instances, in milliseconds. 

```promql
1000 * histogram_quantile(
  0.90,
  sum by (le) (
    rate(flask_http_request_duration_seconds_bucket{job="ec2"}[$__rate_interval])
  )
)

```
