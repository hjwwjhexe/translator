# Простая программа на Python
def add(a, b):
    result = a + b
    return result

def main():
    x = 10
    y = 20
    sum = add(x, y)
    
    if sum > 25:
        result = sum * 2
    else:
        result = sum
    
    return result