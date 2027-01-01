# Test the failure path

The happy path is the least informative test. What matters is what happens when input is bad, the network drops, the file is missing, or the job runs twice.

## In practice

- Exercise empty, malformed, and boundary inputs on purpose.
- Check the error message a human will actually see.
- Verify recovery, not only detection.

## Watch out

Untested error handling is a guess wearing a uniform.
