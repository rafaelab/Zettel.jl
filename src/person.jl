export
	PersonName


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	PersonName

Simple representation of one person's name.
Parts that are absent are empty strings.

# Fields
- `firstName` [`String`]: first given name
- `middleName` [`String`]: other given names
- `lastName` [`String`]: family name with its prefix (e.g. `"van der Berg"`), or the whole name of a collaboration
- `suffix` [`String`]: suffix (e.g. `"Jr."`)

# Constructors
- `PersonName(firstName, middleName, lastName, suffix)`
- `PersonName(firstName, middleName, lastName)`: without suffix
- `PersonName(firstName, lastName)`: without middle name and suffix
"""
struct PersonName
	firstName::String
	middleName::String
	lastName::String
	suffix::String
end

PersonName(firstName::String, middleName::String, lastName::String) = PersonName(firstName, middleName, lastName, "")
PersonName(firstName::String, lastName::String) = PersonName(firstName, "", lastName, "")


# ----------------------------------------------------------------------------------------------- #
