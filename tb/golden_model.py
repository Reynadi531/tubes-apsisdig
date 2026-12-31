from collections import deque
from pathlib import Path
from random import Random


def moving_average(samples):
    history = deque([0, 0, 0, 0], maxlen=4)
    for sample in samples:
        if not 0 <= sample <= 255:
            raise ValueError("sample must fit in 8 bits")
        history.append(sample)
        yield sum(history) // 4


def scenario(name, samples):
    yield f"scenario 0 0 {name}"
    yield "reset 0 0 -"
    values = [sample for sample in samples if sample is not None]
    expected = iter(moving_average(values))
    for sample in samples:
        if sample is None:
            yield "idle 5 0 -"
        else:
            yield f"sample {sample} {next(expected)} -"
    yield "idle 5 0 -"


def generate_vectors():
    rng = Random(0xA5D16)
    scenarios = {
        "reset_warm_start": [4, 8, 12, 16, 20],
        "constant_zero": [0] * 8,
        "constant_max": [255] * 8,
        "step": [0] * 4 + [200] * 5 + [0] * 5,
        "impulse": [0, 0, 255, 0, 0, 0, 0, 0],
        "alternating": [0, 255] * 6,
        "arithmetic_boundaries": [0, 1, 254, 255, 255, 255, 255, 255, 254, 1, 0],
        "random_seed_A5D16": [rng.randrange(256) for _ in range(512)],
        "back_to_back": [13, 27, 94, 23, 155, 91, 0, 6],
        "idle_gaps": [None, 21, None, 90, None, 0, None, 255, None, 72, None],
    }

    for name, samples in scenarios.items():
        yield from scenario(name, samples)

    for wait_cycles, state in enumerate(("SUB_OLD", "ADD_NEW", "OUTPUT")):
        yield f"scenario 0 0 reset_in_{state}"
        yield "reset 0 0 -"
        yield f"sample 255 {next(moving_average([255]))} -"
        yield f"idle {wait_cycles} 0 -"
        yield "reset 0 0 -"
        for sample, expected in zip([20, 60], moving_average([20, 60])):
            yield f"sample {sample} {expected} -"
        yield "idle 5 0 -"


if __name__ == "__main__":
    vectors = Path(__file__).with_name("test_vectors.txt")
    vectors.write_text("\n".join(generate_vectors()) + "\n", encoding="ascii")
