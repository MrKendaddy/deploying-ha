# API Service

| Category     | SLI                                                                                                                                                                                                                                                                             | SLO                                               |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------- |
| Availability | Percentage of recorded Flask API requests that return an HTTP 2xx response over a rolling 5-minute window. Divide successful requests by all recorded requests and multiply by 100.                                                                                             | 99% availability                                  |
| Latency      | The 90th percentile (p90) of recorded Flask request durations over a rolling 5-minute window, expressed in milliseconds. Use the request-duration histogram across the monitored web servers.                                                                                   | 90% of requests complete in under 100 ms          |
| Error Budget | Percentage of the lab's failure allowance remaining over a rolling 5-minute window. The allowed failure count is 20% of all recorded requests. Subtract the observed non-2xx requests from the allowed failure count, divide by the allowed failure count, and multiply by 100. | Up to 20% of requests may fail for this lab panel |
| Throughput   | Average number of successful HTTP 2xx requests per second over a rolling 5-minute window, summed across the monitored web servers.                                                                                                                                              | 5 successful requests per second                  |

The dashboard uses Flask metrics collected by Prometheus. When no requests
are recorded in a window, availability and remaining error budget are undefined.

The error-budget panel uses the assignment's separate 20% failure allowance.
A 99% availability SLO implies a 1% failure budget over the same requests
and measurement window.
