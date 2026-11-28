/* LiveNiro fixture: a console C program (no GUI). A tiny bank menu driven by typed input. */
#include <stdio.h>

int main(void) {
    double balance = 1200.0, amount;
    int choice = 0;
    printf("==============================\n");
    printf("      Campus Bank (v1.0)\n");
    printf("==============================\n");
    while (choice != 4) {
        printf("\n1. Check balance\n2. Deposit\n3. Withdraw\n4. Exit\nChoose an option: ");
        fflush(stdout);
        if (scanf("%d", &choice) != 1) break;
        switch (choice) {
            case 1: printf("Balance: %.2f BDT\n", balance); break;
            case 2:
                printf("Amount to deposit: "); fflush(stdout);
                scanf("%lf", &amount); balance += amount;
                printf("Deposited %.2f. New balance: %.2f BDT\n", amount, balance); break;
            case 3:
                printf("Amount to withdraw: "); fflush(stdout);
                scanf("%lf", &amount);
                if (amount > balance) printf("Insufficient funds.\n");
                else { balance -= amount; printf("Withdrew %.2f. New balance: %.2f BDT\n", amount, balance); }
                break;
            case 4: printf("Goodbye!\n"); break;
            default: printf("Invalid option.\n");
        }
    }
    return 0;
}
