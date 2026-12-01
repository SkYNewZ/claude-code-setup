## Commands

```bash
make verify        # the gate: format check, lint, types, tests, mutation on the diff, build
make check         # format check, lint, types (fast)
make test
make mutate        # mutation testing on the diff against __BASE__; fails under __THRESHOLD__ %
make mutate-full   # mutation testing on the whole code base (CI)
make fmt
```

`make verify` is the command the Definition of Done and CI run. Mutation reports land in `reports/mutation/`;
surviving mutants are printed as `survivor file:line`.
