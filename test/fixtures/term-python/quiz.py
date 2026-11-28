"""LiveNiro fixture: a console Python program (no GUI). A three-question quiz."""

QUESTIONS = [
    ("What does CPU stand for?", "central processing unit"),
    ("Which data structure is FIFO?", "queue"),
    ("What is 2 to the power of 10?", "1024"),
]


def main():
    print("=" * 34)
    print("       CS Basics Quiz")
    print("=" * 34)
    name = input("\nYour name: ")
    score = 0
    for i, (q, a) in enumerate(QUESTIONS, 1):
        answer = input(f"\nQ{i}. {q}\n> ")
        if answer.strip().lower() == a:
            score += 1
            print("Correct!")
        else:
            print(f"Not quite. The answer is: {a}")
    print(f"\nWell done, {name}: {score}/{len(QUESTIONS)}")


if __name__ == "__main__":
    main()
